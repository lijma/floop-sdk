/** Create a feedback client for an existing Floop version. The host owns the UI. */
export function createFeedbackClient({ serverUrl, projectId, versionId, feedbackKey }) {
  const endpoint = new URL(
    `/api/v1/feedback/${encodeURIComponent(projectId)}/${encodeURIComponent(versionId)}`,
    serverUrl,
  );
  return {
    async submitFeedback({ feedbackId = crypto.randomUUID(), body, context = {}, selection, attachments = [] }) {
      const response = await fetch(endpoint, {
        method: "POST",
        headers: { Authorization: `Bearer ${feedbackKey}`, "Content-Type": "application/json" },
        body: JSON.stringify({ feedbackId, body, context, selection, attachments }),
      });
      if (!response.ok) throw new Error(`Feedback submission failed (${response.status})`);
      return response.json();
    },
  };
}

/** Return a stable selector and relative bounding rectangle when possible. */
export function describeElement(element) {
  const segments = [];
  let node = element;
  while (node) {
    if (node.id) {
      segments.unshift("#" + CSS.escape(node.id));
      break;
    }
    const tag = node.localName;
    const siblings = node.parentElement ? Array.from(node.parentElement.children).filter(item => item.localName === tag) : [node];
    segments.unshift(siblings.length > 1 ? `${tag}:nth-of-type(${siblings.indexOf(node) + 1})` : tag);
    node = node.parentElement;
  }
  const rect = element.getBoundingClientRect();
  return {
    selector: segments.join(" > "),
    rect: { x: rect.x, y: rect.y, width: rect.width, height: rect.height },
    viewport: { width: window.innerWidth, height: window.innerHeight },
    page: window.location.origin + window.location.pathname,
  };
}

/** Enter element selection and return a cancel callback; the host renders any feedback form. */
export function selectElement(onSelect, { onHover = () => {}, onCancel = () => {} } = {}) {
  const hover = event => onHover(describeElement(event.target));
  const cancel = () => {
    cleanup();
    onCancel();
  };
  const keydown = event => { if (event.key === "Escape") cancel(); };
  const click = event => {
    event.preventDefault();
    event.stopImmediatePropagation();
    cleanup();
    onSelect(describeElement(event.target));
  };
  function cleanup() {
    document.removeEventListener("pointermove", hover, true);
    document.removeEventListener("click", click, true);
    document.removeEventListener("keydown", keydown, true);
  }
  document.addEventListener("pointermove", hover, true);
  document.addEventListener("click", click, true);
  document.addEventListener("keydown", keydown, true);
  return cancel;
}

/** Capture a drag rectangle in viewport coordinates, without supplying any UI. */
export function selectRegion(onSelect, { onHover = () => {}, onCancel = () => {} } = {}) {
  let start;
  const rectangle = event => ({
    x: Math.min(start.x, event.clientX),
    y: Math.min(start.y, event.clientY),
    width: Math.abs(event.clientX - start.x),
    height: Math.abs(event.clientY - start.y),
  });
  const pointerdown = event => {
    event.preventDefault();
    event.stopImmediatePropagation();
    start = {x:event.clientX, y:event.clientY};
  };
  const pointermove = event => { if (start) onHover(rectangle(event)); };
  const pointerup = event => {
    if (!start) return;
    event.preventDefault();
    event.stopImmediatePropagation();
    cleanup();
    onSelect({
      element: "region",
      rect: rectangle(event),
      viewport: {width:window.innerWidth, height:window.innerHeight},
      page: window.location.origin + window.location.pathname,
    });
  };
  const cancel = () => { cleanup(); onCancel(); };
  const keydown = event => { if (event.key === "Escape") cancel(); };
  function cleanup() {
    document.removeEventListener("pointerdown", pointerdown, true);
    document.removeEventListener("pointermove", pointermove, true);
    document.removeEventListener("pointerup", pointerup, true);
    document.removeEventListener("keydown", keydown, true);
  }
  document.addEventListener("pointerdown", pointerdown, true);
  document.addEventListener("pointermove", pointermove, true);
  document.addEventListener("pointerup", pointerup, true);
  document.addEventListener("keydown", keydown, true);
  return cancel;
}
