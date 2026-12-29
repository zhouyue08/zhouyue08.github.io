#!/bin/sh
# 500 独赢赔率采集 —— 一条命令装好并能自愈
# 用法： curl -fsSL https://raw.githubusercontent.com/zhouyue08/zhouyue08.github.io/main/odds/install.sh | sh
# 或指定目录： ... | sh -s /opt/odds500
DIR="${1:-$HOME/odds500}"
mkdir -p "$DIR" && cd "$DIR" || { echo "目录创建失败"; exit 1; }
echo "[1/4] 目录 $DIR"

# 1) 取脚本：两个源轮流试
OK=0
for SRC in https://raw.githubusercontent.com/zhouyue08/zhouyue08.github.io/main/odds/feed_ou.py https://zhouyue08.github.io/odds/feed_ou.py; do
  if curl -fsSL --max-time 30 "$SRC?v=1" -o feed_ou.py.new && [ -s feed_ou.py.new ]; then
    mv feed_ou.py.new feed_ou.py
    echo "[2/4] 脚本已就位 $(wc -c < feed_ou.py) 字节 (来自 $SRC)"
    OK=1
    break
  fi
done
if [ "$OK" = 0 ]; then
  if [ -f feed_ou.py ]; then
    echo "[2/4] 下载失败，沿用本地旧脚本"
  else
    echo "[2/4] 下载失败且无本地脚本，退出"; exit 1
  fi
fi

# 2) 停掉旧实例（避免双跑重复推送）
pkill -f "python3 feed_ou\.py" 2>/dev/null && sleep 1

# 3) 起采集
setsid nohup python3 feed_ou.py >> feed_ou.log 2>&1 < /dev/null &
echo "[3/4] 采集已启动，等首轮推送…"

# 4) 装守护：30 秒巡检，掉了就拉
cat > guard.sh <<'GUARD'
#!/bin/sh
D=$(cd "$(dirname "$0")" && pwd)
while :; do
  if ! pgrep -f "python3 feed_ou\.py" >/dev/null; then
    ( cd "$D" && setsid nohup python3 feed_ou.py >> feed_ou.log 2>&1 < /dev/null & )
    echo "[$(date '+%F %T')] 重启 feed_ou" >> guard.log
    sleep 5
  fi
  sleep 30
done
GUARD
chmod +x guard.sh
pgrep -f "guard\.sh" >/dev/null || setsid nohup ./guard.sh >> guard.log 2>&1 < /dev/null &

sleep 12
echo "[4/4] 最近日志："
tail -3 feed_ou.log 2>/dev/null
echo "-----"
echo "完成。手机看板：https://zhouyue08.github.io/"
echo "查状态： tail -f $DIR/feed_ou.log"
echo "重启全部： sh $DIR/install.sh"
