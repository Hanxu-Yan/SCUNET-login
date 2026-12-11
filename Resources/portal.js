(() => {
  const here = new URL(location.href);
  if (here.hostname !== "192.168.2.135" || !["", "80", "8080", "443"].includes(here.port)) return "other";
  if (/\/success\.jsp$/i.test(here.pathname) &&
      /您已成功连接校园网|登录成功/.test(document.title + " " + document.body.innerText)) return "online";
  if (!here.pathname.startsWith("/eportal/")) return "other";

  const account = document.getElementById("username");
  const password = document.getElementById("pwd");
  const submit = document.getElementById("loginLink");
  if (!account || !password || !submit) return "other";
  const visible = (element) => element && element.getClientRects().length > 0 &&
    getComputedStyle(element).visibility !== "hidden";
  if (window.__scuUserInteracted || !visible(submit) || !visible(password)) return "manual";
  if (!account.value.trim() || !password.value) return "manual";
  for (const id of ["validCode", "operatorUserId", "operatorPwd"]) {
    const field = document.getElementById(id);
    if (visible(field) && !field.value.trim()) return "manual";
  }
  // The portal submits its own form. No field values leave this page.
  if (window.__scuSubmitted) return "manual";
  window.__scuSubmitted = true;
  submit.click();
  return "submitted";
})()
