function _root_of(rootId) {
  const root = document.getElementById(rootId);

  if (root == null) {
    throw new Error(`Missing root element: ${rootId}`);
  }

  return root;
}

const _dialogFocusStack = [];

function _focusable_in(container) {
  const selector = [
    "a[href]",
    "button:not([disabled])",
    "input:not([disabled])",
    "textarea:not([disabled])",
    "select:not([disabled])",
    '[tabindex]:not([tabindex="-1"])',
  ].join(",");
  return Array.from(container.querySelectorAll(selector)).filter((el) => {
    if (!(el instanceof HTMLElement)) return false;
    if (el.closest("[inert]")) return false;
    return el.offsetParent !== null || el === document.activeElement;
  });
}

function _sync_dialog_focus(root) {
  const activeShells = Array.from(
    root.querySelectorAll('[data-k-dialog-shell="true"]')
  ).filter((el) => el instanceof HTMLElement);
  const activeSet = new Set(activeShells);

  let poppedPrevFocus = null;
  for (let i = _dialogFocusStack.length - 1; i >= 0; i--) {
    if (!activeSet.has(_dialogFocusStack[i].shell)) {
      const removed = _dialogFocusStack.splice(i, 1)[0];
      if (poppedPrevFocus == null) {
        poppedPrevFocus = removed.prevFocus;
      }
    }
  }

  for (const shell of activeShells) {
    if (!_dialogFocusStack.some((entry) => entry.shell === shell)) {
      const prev =
        document.activeElement instanceof HTMLElement
          ? document.activeElement
          : null;
      _dialogFocusStack.push({ shell, prevFocus: prev });
    }
  }

  if (_dialogFocusStack.length > 0) {
    const top = _dialogFocusStack[_dialogFocusStack.length - 1].shell;
    if (!(document.activeElement instanceof Node) || !top.contains(document.activeElement)) {
      const focusables = _focusable_in(top);
      const target =
        focusables[0] ?? top.querySelector('[role="dialog"], [tabindex="-1"]');
      if (target instanceof HTMLElement) {
        target.focus({ preventScroll: true });
      }
    }
  } else if (poppedPrevFocus instanceof HTMLElement && poppedPrevFocus.isConnected) {
    poppedPrevFocus.focus({ preventScroll: true });
  }
}

function _mount_html(rootId, html) {
  const root = _root_of(rootId);
  root.innerHTML = html;
  _sync_dialog_focus(root);
}

function _attach_events(rootId) {
  const root = _root_of(rootId);

  if (root.dataset.kokaAttached === "true") {
    return;
  }

  root.dataset.kokaAttached = "true";

  root.addEventListener("click", (event) => {
    const target = event.target;

    if (!(target instanceof Element)) {
      return;
    }

    const clickable = target.closest("[data-k-click]");

    if (clickable instanceof HTMLElement) {
      const payload = String(clickable.dataset.kClick ?? "");
      globalThis.__kokaDispatchClick?.(payload);
    }
  });

  root.addEventListener("input", (event) => {
    const target = event.target;

    if (
      !(target instanceof HTMLInputElement) &&
      !(target instanceof HTMLTextAreaElement)
    ) {
      return;
    }

    const channel = target.dataset.kInput;

    if (typeof channel === "string") {
      globalThis.__kokaDispatchInput?.(channel, target.value);
    }
  });

  root.addEventListener("keydown", (event) => {
    const target = event.target;

    if (
      !(target instanceof HTMLInputElement) &&
      !(target instanceof HTMLTextAreaElement)
    ) {
      return;
    }

    if (event.key !== "Enter") {
      return;
    }

    const payload = target.dataset.kEnter;

    if (typeof payload === "string") {
      event.preventDefault();
      globalThis.__kokaDispatchClick?.(payload);
    }
  });

  window.addEventListener("keydown", (event) => {
    if (event.key === "Tab") {
      const dialogShell = _active_dialog_shell(root);
      if (!(dialogShell instanceof HTMLElement)) {
        return;
      }
      const focusables = _focusable_in(dialogShell);
      if (focusables.length === 0) {
        event.preventDefault();
        const fallback = dialogShell.querySelector('[role="dialog"], [tabindex="-1"]');
        if (fallback instanceof HTMLElement) {
          fallback.focus({ preventScroll: true });
        }
        return;
      }
      const first = focusables[0];
      const last = focusables[focusables.length - 1];
      const active = document.activeElement;
      if (event.shiftKey) {
        if (active === first || !(active instanceof Node) || !dialogShell.contains(active)) {
          event.preventDefault();
          last.focus();
        }
      } else if (active === last || !(active instanceof Node) || !dialogShell.contains(active)) {
        event.preventDefault();
        first.focus();
      }
      return;
    }

    if (event.key !== "Escape") {
      if (event.defaultPrevented) {
        return;
      }
      const editable =
        event.target instanceof HTMLInputElement ||
        event.target instanceof HTMLTextAreaElement ||
        (event.target instanceof HTMLElement && event.target.isContentEditable);
      const hasModifier = event.altKey || event.ctrlKey || event.metaKey;
      if (editable && !hasModifier) {
        return;
      }
      const combo = `${event.altKey ? "Alt+" : ""}${event.ctrlKey ? "Ctrl+" : ""}${event.metaKey ? "Meta+" : ""}${event.key}`;
      const shortcuts = Array.from(root.querySelectorAll("[data-k-shortcut-key]"));
      for (let i = shortcuts.length - 1; i >= 0; i--) {
        const el = shortcuts[i];
        if (!(el instanceof HTMLElement)) continue;
        const expected = el.dataset.kShortcutKey;
        if (expected === combo || expected === event.key) {
          const payload = el.dataset.kShortcutPayload;
          if (typeof payload === "string" && payload !== "") {
            event.preventDefault();
            globalThis.__kokaDispatchClick?.(payload);
            return;
          }
        }
      }
      return;
    }

    const dialogShell = _active_dialog_shell(root);

    if (!(dialogShell instanceof HTMLElement)) {
      const escShortcuts = Array.from(root.querySelectorAll('[data-k-shortcut-key="Escape"]'));
      if (escShortcuts.length > 0) {
        const topEsc = escShortcuts[escShortcuts.length - 1];
        if (topEsc instanceof HTMLElement && topEsc.dataset.kShortcutPayload) {
          event.preventDefault();
          globalThis.__kokaDispatchClick?.(topEsc.dataset.kShortcutPayload);
        }
      }
      return;
    }

    const payload = dialogShell.dataset.kDialogClose;

    if (typeof payload !== "string" || payload === "") {
      return;
    }

    event.preventDefault();
    globalThis.__kokaDispatchClick?.(payload);
  });

  window.addEventListener("hashchange", () => {
    globalThis.__kokaDispatchRoute?.(_browser_hash());
  });
}

function _active_dialog_shell(root) {
  const shells = root.querySelectorAll("[data-k-dialog-shell='true']");
  if (shells.length === 0) {
    return null;
  }
  const top = shells[shells.length - 1];
  return top instanceof HTMLElement ? top : null;
}

function _reindex_kpath(el, newPath) {
  if (!(el instanceof Element)) {
    return;
  }
  const oldPath = el.getAttribute("data-kpath");
  el.setAttribute("data-kpath", newPath);
  if (oldPath != null && oldPath !== "" && oldPath !== newPath) {
    const prefix = `${oldPath}.`;
    const descendants = el.querySelectorAll("[data-kpath]");
    for (let i = 0; i < descendants.length; i++) {
      const node = descendants[i];
      const currentPath = node.getAttribute("data-kpath");
      if (currentPath != null && currentPath.startsWith(prefix)) {
        node.setAttribute("data-kpath", `${newPath}${currentPath.slice(oldPath.length)}`);
      }
    }
    return;
  }
  const children = el.children;
  for (let i = 0; i < children.length; i++) {
    _reindex_kpath(children[i], `${newPath}.${i}`);
  }
}

function _sync_children(rootId, path, planStr, newHtml) {
  const parent = _node_at(rootId, path);

  if (!(parent instanceof Element)) {
    return;
  }

  const oldChildren = Array.from(parent.children);
  const plan = planStr === "" ? [] : String(planStr).split(",");
  const template = document.createElement("template");
  template.innerHTML = String(newHtml || "");
  const newNodes = Array.from(template.content.children);

  let newCursor = 0;
  const keptIndices = new Set();
  const desired = [];

  for (let j = 0; j < plan.length; j++) {
    const token = plan[j];
    if (token === "new") {
      const created = newNodes[newCursor++];
      if (created instanceof Element) {
        desired.push({ node: created, reindex: false });
      }
    } else {
      const oldIdx = Number(token);
      if (Number.isInteger(oldIdx) && oldIdx >= 0 && oldIdx < oldChildren.length) {
        keptIndices.add(oldIdx);
        desired.push({ node: oldChildren[oldIdx], reindex: oldIdx !== j });
      }
    }
  }

  for (let i = 0; i < oldChildren.length; i++) {
    if (!keptIndices.has(i)) {
      oldChildren[i].remove();
    }
  }

  for (let j = 0; j < desired.length; j++) {
    const entry = desired[j];
    const currentAt = parent.children[j] ?? null;
    if (currentAt !== entry.node) {
      parent.insertBefore(entry.node, currentAt);
    }
    if (entry.reindex) {
      _reindex_kpath(entry.node, `${path}.${j}`);
    }
  }
  _sync_dialog_focus(_root_of(rootId));
}

function _patch_html(rootId, path, html) {
  const root = _root_of(rootId);

  if (path === "0") {
    root.innerHTML = html;
    _sync_dialog_focus(root);
    return;
  }

  const current = root.querySelector(`[data-kpath="${path}"]`);

  if (current == null) {
    return;
  }

  const template = document.createElement("template");
  template.innerHTML = html.trim();
  const next = template.content.firstElementChild;

  if (next != null) {
    current.replaceWith(next);
  }
  _sync_dialog_focus(root);
}

function _node_at(rootId, path) {
  const root = _root_of(rootId);

  if (path === "0") {
    return root.querySelector('[data-kpath="0"]') ?? root.firstElementChild;
  }

  return root.querySelector(`[data-kpath="${path}"]`);
}

function _patch_attr(rootId, path, attrName, attrValue) {
  const current = _node_at(rootId, path);

  if (!(current instanceof Element)) {
    return;
  }

  if (attrName === "value" && current instanceof HTMLTextAreaElement) {
    if (current.value !== attrValue) {
      current.value = attrValue;
    }
  } else {
    current.setAttribute(attrName, attrValue);
    if (attrName === "value" && current instanceof HTMLInputElement) {
      if (current.value !== attrValue) {
        current.value = attrValue;
      }
    }
  }
  if (attrName === "data-k-dialog-shell") {
    _sync_dialog_focus(_root_of(rootId));
  }
}

function _clear_attr(rootId, path, attrName) {
  const current = _node_at(rootId, path);

  if (!(current instanceof Element)) {
    return;
  }

  current.removeAttribute(attrName);

  if (
    attrName === "value" &&
    (current instanceof HTMLInputElement ||
      current instanceof HTMLTextAreaElement)
  ) {
    if (current.value !== "") {
      current.value = "";
    }
  }
  if (attrName === "inert" && current.dataset.kDialogShell === "true") {
    _sync_dialog_focus(_root_of(rootId));
  }
}

function _patch_text(rootId, path, text) {
  const current = _node_at(rootId, path);

  if (!(current instanceof Element)) {
    return;
  }

  if (current.textContent !== text) {
    current.textContent = text;
  }
}

function _sync_input(rootId, fieldName, value) {
  const root = _root_of(rootId);
  const field = root.querySelector(`[data-k-input="${fieldName}"]`);

  if (
    field instanceof HTMLInputElement ||
    field instanceof HTMLTextAreaElement
  ) {
    if (field.value !== value) {
      field.value = value;
    }
  }
}

function _browser_hash() {
  return String(window.location.hash || "").replace(/^#/, "");
}

function _browser_set_hash(routeName) {
  const nextHash = `#${String(routeName || "overview")}`;

  if (window.location.hash !== nextHash) {
    window.location.hash = nextHash;
  }
}

function _browser_focus(rootId, fieldName) {
  const root = _root_of(rootId);
  const field =
    root.querySelector(`[data-k-effect="${fieldName}"]`) ||
    root.querySelector(`[data-k-input="${fieldName}"]`);

  if (field instanceof HTMLElement && typeof field.focus === "function") {
    try {
      field.focus({ preventScroll: true });
    } catch (_error) {
      field.focus();
    }
  }
}

function _browser_flash_marker(rootId, markerName, className) {
  const root = _root_of(rootId);
  const target = root.querySelector(`[data-k-effect="${markerName}"]`);

  if (!(target instanceof HTMLElement)) {
    return;
  }

  target.classList.remove(className);
  void target.offsetWidth;
  target.classList.add(className);

  window.setTimeout(() => {
    target.classList.remove(className);
  }, 360);
}

function _browser_now_label() {
  return new Date().toLocaleTimeString("en-US", {
    hour12: false,
    hour: "2-digit",
    minute: "2-digit",
    second: "2-digit",
  });
}

function _browser_confirm(message) {
  return window.confirm(message);
}

function _browser_log(message) {
  console.log(message);
}

const _active_timers = new Map();

function _browser_schedule_timer(timerKey, delayMs, payload) {
  _browser_cancel_timer(timerKey);
  const key = String(timerKey);
  const handle = window.setTimeout(
    () => {
      _active_timers.delete(key);
      globalThis.__kokaDispatchClick?.(String(payload));
    },
    Number(delayMs) || 0,
  );
  _active_timers.set(key, handle);
}

function _browser_cancel_timer(timerKey) {
  const key = String(timerKey);
  const existing = _active_timers.get(key);
  if (existing !== undefined) {
    window.clearTimeout(existing);
    _active_timers.delete(key);
  }
}

function _browser_schedule_click(payload, delay) {
  window.setTimeout(
    () => {
      globalThis.__kokaDispatchClick?.(String(payload));
    },
    Number(delay) || 0,
  );
}

function _html_escape(text) {
  return String(text)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&#39;");
}

let _current_root_id = "app";

function _set_root_id(id) {
  _current_root_id = String(id);
}

function _dom_focus(fieldName) {
  _browser_focus(_current_root_id, fieldName);
}

function _dom_flash(markerName, className) {
  _browser_flash_marker(_current_root_id, markerName, className);
}
