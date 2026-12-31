"use strict";
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
if (location.protocol === "http:" && location.hostname === "127.0.0.1") {
  window.__PLUMBLINE_NATIVE_HOST__ = {
    async invoke(command,args) {
      const response = await fetch("/invoke", {method:"POST",
        headers:{"Content-Type":"application/json","X-Plumbline-Command":"1"},
        body:JSON.stringify({command,args})});
      const result=await response.json();
      if (!response.ok) throw new Error(result.error || "Native host refused request");
      return result.result;
    }
  };
}
