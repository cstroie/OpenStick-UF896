#!/usr/bin/awk -f
# snmpd pass_persist agent, serves LM-SENSORS-MIB (.1.3.6.1.4.1.2021.13.16) from sysfs
#   lmTempSensorsTable (.2): /sys/class/thermal/thermal_zoneN       value in milli-degC
#   lmMiscSensorsTable (.5): cpuN scaling_cur_freq (kHz), cooling_deviceN cur_state
# To add sensors: add a block in init() calling add(table, name, path).
function rd(p,   v) {
  v = ""
  if ((getline v < p) > 0) { close(p); return v }
  close(p); return ""
}
function add(tbl, name, path,   n) {
  n = ++cnt[tbl]
  rows[tbl, n] = name; paths[tbl, n] = path
}
function build(tbl,   c, i, o) {
  for (c = 1; c <= 3; c++)
    for (i = 1; i <= cnt[tbl]; i++) {
      o = BASE "." tbl ".1." c "." i
      N++; OID[N] = o; COL[N] = c; TBL[N] = tbl; ROW[N] = i
      IDX[o] = N
    }
}
function init(   i, t) {
  BASE = ".1.3.6.1.4.1.2021.13.16"
  for (i = 0; (t = rd("/sys/class/thermal/thermal_zone" i "/type")) != ""; i++)
    add(2, t, "/sys/class/thermal/thermal_zone" i "/temp")
  for (i = 0; (t = rd("/sys/devices/system/cpu/cpu" i "/cpufreq/scaling_cur_freq")) != ""; i++)
    add(5, "cpu" i "-freq-kHz", "/sys/devices/system/cpu/cpu" i "/cpufreq/scaling_cur_freq")
  for (i = 0; (t = rd("/sys/class/thermal/cooling_device" i "/type")) != ""; i++)
    add(5, "cooling-" t "-state", "/sys/class/thermal/cooling_device" i "/cur_state")
  build(2); build(5)
}
function cmp(a, b,   x, y, i, n, m) {      # numeric OID compare: <0, 0, >0
  n = split(a, x, "."); m = split(b, y, ".")
  for (i = 1; i <= n && i <= m; i++)
    if (x[i] + 0 != y[i] + 0) return (x[i] + 0 < y[i] + 0) ? -1 : 1
  return n - m
}
function reply(k,   c) {
  c = COL[k]
  print OID[k]
  if (c == 1) { print "integer"; print ROW[k] }
  else if (c == 2) { print "string"; print rows[TBL[k], ROW[k]] }
  else { print "gauge"; v = rd(paths[TBL[k], ROW[k]]); print (v == "" ? 0 : v) }
}
BEGIN {
  init()
  while ((getline line) > 0) {
    if (line == "PING") { print "PONG" }
    else if (line == "get") {
      getline q
      if (q in IDX) reply(IDX[q]); else print "NONE"
    } else if (line == "getnext") {
      getline q
      found = 0
      for (k = 1; k <= N; k++) if (cmp(OID[k], q) > 0) { reply(k); found = 1; break }
      if (!found) print "NONE"
    } else if (line == "set") {
      getline; getline; print "not-writable"
    }
    fflush()
  }
}
