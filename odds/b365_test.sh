#!/bin/sh
# bet365 主站可达性测试（在荷兰容器里执行，只发 4 条请求，不登录、不遍历）
UA='Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36'
echo "== 1 DNS =="
getent hosts www.bet365.com || echo dns_fail
echo "== 2 main site direct (no follow) =="
curl -sS -m 25 -o /dev/null -A "$UA" -H 'Accept-Language: zh-CN,zh;q=0.9,en;q=0.8' \
  -w "code=%{http_code} redirect=%{redirect_url} ip=%{remote_ip} t=%{time_total}\n" \
  https://www.bet365.com/ 2>&1
echo "== 3 follow redirects =="
curl -sSL -m 40 -o /root/b365.html -A "$UA" -H 'Accept-Language: zh-CN,zh;q=0.9,en;q=0.8' \
  -w "effective=%{url_effective} code=%{http_code} bytes=%{size_download}\n" \
  https://www.bet365.com/ 2>&1
echo "== 4 page markers =="
grep -o -i '<title>[^<]*' /root/b365.html 2>/dev/null | head -2
grep -o -i -E 'bet365\.(nl|com|es|it|de)|not available|unavailable|restricted|region|login' /root/b365.html 2>/dev/null | sort | uniq -c | sort -rn | head -8
echo "== 5 sports path =="
curl -sS -m 20 -o /dev/null -A "$UA" -w "code=%{http_code} size=%{size_download}\n" https://www.bet365.com/sports/ 2>&1
echo "== done =="
