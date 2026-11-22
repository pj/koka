/*---------------------------------------------------------------------------
  Copyright 2026, Koka contributors.

  This is free software; you can redistribute it and/or modify it under the
  terms of the Apache License, Version 2.0. A copy of the License can be
  found in the LICENSE file at the root of this distribution.
---------------------------------------------------------------------------*/
var _env_os = null;
if ($std_core.host()=="node") {
  _env_os = await import("os");
}

export function _os_host_name() {
  return (_env_os ? _env_os.hostname() : "");
}

export function _os_user_name() {
  if (!_env_os) return "";
  try { return _env_os.userInfo().username; }
  catch(e) { return (process.env.USER || process.env.USERNAME || ""); }
}

export function _os_process_id() {
  return (typeof process !== 'undefined' ? process.pid : 0);
}

export function _os_release() {
  return (_env_os ? _env_os.release() : "");
}

export function _os_total_memory() {
  return (_env_os ? _env_os.totalmem() : 0);
}

export function _os_cpu_count() {
  if (!_env_os) return 1;
  return (typeof _env_os.availableParallelism === "function" ? _env_os.availableParallelism() : _env_os.cpus().length);
}
