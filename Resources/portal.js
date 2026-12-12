(() => {
  const here = new URL(location.href);
  if (!["http:", "https:"].includes(here.protocol) || here.hostname !== "192.168.2.135" ||
      !["", "80", "8080", "443"].includes(here.port) || here.username || here.password) return "other";
  if (/\/success\.jsp$/i.test(here.pathname) &&
      /您已成功连接校园网|登录成功/.test(document.title + " " + document.body.innerText)) return "online";
  if (!here.pathname.startsWith("/eportal/")) return "other";

  const account = document.getElementById("username");
  const password = document.getElementById("pwd");
  const submit = document.getElementById("loginLink");
  const loginPage = here.pathname.toLowerCase() === "/eportal/index.jsp";
  if (!(account instanceof HTMLInputElement) || !(password instanceof HTMLInputElement) ||
      password.type !== "password" || !submit) return loginPage ? "loading" : "other";
  const visible = (element) => element && element.getClientRects().length > 0 &&
    getComputedStyle(element).visibility !== "hidden";
  if (!canSubmit || (!replaceExisting && (window.__scuUserInteracted || window.__scuSubmitted))) return "manual";
  if (!visible(submit) || submit.disabled) return "loading";

  if (loginPage && savedAccount && savedPassword) {
    if (!replaceExisting && account.value.trim() && account.value.trim() !== savedAccount) return "differentAccount";
    const pair = [[account, savedAccount], [password, savedPassword]];
    if (pair.some(([field, value]) => field.value !== value && (field.disabled || field.readOnly))) return "manual";
    for (const [field, value] of pair) {
      if (field.value !== value) {
        field.value = value;
        field.dispatchEvent(new Event("input", {bubbles: true}));
        field.dispatchEvent(new Event("change", {bubbles: true}));
      }
    }
  }
  if (!account.value.trim() || !password.value) return loginPage ? "empty" : "manual";
  for (const id of ["validCode", "operatorUserId", "operatorPwd"]) {
    const field = document.getElementById(id);
    if (visible(field) && !field.value.trim()) return "manual";
  }
  for (const field of document.querySelectorAll("input[required], select[required]")) {
    if (visible(field) && !field.disabled && !field.validity.valid) return "manual";
  }
  window.__scuSubmitted = true;
  submit.click();
  return "submitted";
})()
