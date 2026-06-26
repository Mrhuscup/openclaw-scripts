#!/bin/bash
# 把 dev 数据库的 supplier_mgmt.db 同步到 metabase 副本
# 注意：metabase 容器在用这个文件，必须用 sqlite3 backup API 而不是 cp
# 因为 cp 会破坏 WAL 状态

SRC="/root/.openclaw/workspace/vendor-shared/instance/dev/supplier_mgmt.db"
DST="/root/.openclaw/workspace/vendor-shared/metabase-data/supplier_mgmt.db"

# 检查源文件
[ ! -f "$SRC" ] && echo "源文件不存在: $SRC" && exit 1

# 改时间戳检查
if [ "$SRC" -nt "$DST" ] || [ ! -f "$DST" ]; then
  # 用 sqlite3 的 .backup 命令（安全）
  sqlite3 "$SRC" ".timeout 5000" ".backup '$DST.tmp'" 2>&1
  if [ -f "$DST.tmp" ] && [ -s "$DST.tmp" ]; then
    # 删除 WAL/SHM 文件，让 metabase 重建
    rm -f "$DST-shm" "$DST-wal"
    mv "$DST.tmp" "$DST"
    chown 2000:2000 "$DST" 2>/dev/null
    echo "[$(date '+%F %T')] 同步成功: $SRC → $DST ($(du -h $DST | cut -f1))"
  else
    echo "[$(date '+%F %T')] 同步失败" >&2
    exit 1
  fi
else
  echo "[$(date '+%F %T')] 无需同步（源未更新）"
fi
