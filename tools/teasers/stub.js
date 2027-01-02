// Deterministic showcase shim (available if mounting embedded web views inside stage.html).
(() => {
  const T = window.parent?.TEASER;
  document.addEventListener("DOMContentLoaded", () => {
    const st = document.createElement("style");
    st.textContent = "[hidden]{display:none!important}";
    document.head.appendChild(st);
  });
  if (T && typeof T.mockFetch === "function") {
    const realFetch = window.fetch.bind(window);
    window.fetch = async (input, init) => {
      const url = typeof input === "string" ? input : input.url;
      const mocked = T.mockFetch(url, init);
      if (mocked !== undefined) {
        return new Response(JSON.stringify(mocked), {
          status: 200,
          headers: { "content-type": "application/json" },
        });
      }
      return realFetch(input, init);
    };
  }
})();
