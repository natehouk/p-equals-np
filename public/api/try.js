// Sends one same-origin GET request from the API guide and shows the answer.
// The API has no authentication, so there is nothing to configure.
(() => {
  const form = document.getElementById("try-form");
  const example = document.getElementById("try-example");
  const path = document.getElementById("try-path");
  const status = document.getElementById("try-status");
  const output = document.getElementById("try-output");
  const allowed = /^\/(api\/(v1\/[\w./?&=,%-]*|openapi\.json)|census\/\w+\/data\.json)$/;
  const limit = 20000;
  let latest = 0;

  status.textContent = "Choose an example or edit the path, then send.";
  example.addEventListener("change", () => {
    path.value = example.value;
  });
  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    const target = path.value.trim();
    const mine = ++latest;
    output.hidden = true;
    if (!allowed.test(target)) {
      status.textContent = "Only GET paths under /api/v1/ on this site can be sent from here.";
      return;
    }
    status.textContent = "Sending GET " + target + " …";
    const started = performance.now();
    try {
      const response = await fetch(target, { method: "GET", redirect: "error", credentials: "omit", cache: "no-store" });
      let text = await response.text();
      if (mine !== latest) return;
      const type = response.headers.get("content-type") || "";
      if (type.includes("json")) {
        try {
          text = JSON.stringify(JSON.parse(text), null, 2);
        } catch {}
      }
      const ms = Math.round(performance.now() - started);
      const version = response.headers.get("x-api-version") || "not sent";
      status.textContent = `${response.status} ${response.statusText} in ${ms} ms. X-API-Version: ${version}. ${type}`.trim();
      output.textContent = text.length > limit ? text.slice(0, limit) + "\n… truncated after " + limit + " characters" : text;
      output.hidden = false;
    } catch (error) {
      if (mine !== latest) return;
      status.textContent = "The request failed: " + (error && error.message ? error.message : "network error");
    }
  });
})();
