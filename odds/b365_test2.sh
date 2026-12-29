#!/bin/sh
# bet365 主站可达性测试 v2：结果直推 ntfy，便于远程读取
UA='Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36'
LOG=/root/b365.out
: > $LOG
echo "host=$(hostname) date=$(date '+%m-%d %H:%M:%S')" >> $LOG
echo "--1 dns--" >> $LOG
getent hosts www.bet365.com >> $LOG 2>&1 || echo dns_fail >> $LOG
echo "--2 direct--" >> $LOG
curl -sS -m 25 -o /dev/null -A "$UA" -H 'Accept-Language: zh-CN,zh;q=0.9,en;q=0.8' -w "code=%{http_code} redirect=%{redirect_url} ip=%{remote_ip} t=%{time_total}\n" https://www.bet365.com/ >> $LOG 2>&1
echo "--3 follow--" >> $LOG
curl -sSL -m 40 -o /root/b365.html -A "$UA" -H 'Accept-Language: zh-CN,zh;q=0.9,en;q=0.8' -w "effective=%{url_effective} code=%{http_code} bytes=%{size_download}\n" https://www.bet365.com/ >> $LOG 2>&1
echo "--4 markers--" >> $LOG
grep -o -i '<title>[^<]*' /root/b365.html 2>/dev/null | head -2 >> $LOG
grep -o -i -E 'bet365\.(nl|com|es|it|de)|not available|unavailable|restricted|region|login' /root/b365.html 2>/dev/null | sort | uniq -c | sort -rn | head -8 >> $LOG
echo "--5 sports--" >> $LOG
curl -sS -m 20 -o /dev/null -A "$UA" -w "code=%{http_code} size=%{size_download}\n" https://www.bet365.com/sports/ >> $LOG 2>&1
echo "--done--" >> $LOG
curl -s -m 25 -H "Title: b365-NL-test" -H "Tags: test" --data-binary @$LOG https://ntfy.mzte.de/odds_k7x2m9q4bj > /root/ntfy_send.txt 2>&1
echo "ntfy_rc=$? at $(date '+%m-%d %H:%M:%S')" >> $LOG
