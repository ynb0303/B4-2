# [Bug] OOM Crash - RSS 증가 뒤 MemoryGuard 종료 여부 확인

상태 · 실측 대기

## 1. Description (현상 설명)

일반 사용자로 `agent-leak-app`을 실행하고, 시간이 지날수록 프로세스의 물리 메모리 사용량이 커지다가 앱이 종료되는지 확인한다. 기동 시각, 장애 시각, 실행 설정을 기록한다.

## 2. Evidence & Logs (증거 자료)

- `monitor.sh`에서 기동 직후, 증가 중간, 종료 직전의 시각과 RSS를 기록한다. RSS 단위는 KiB다.
- 콘솔과 앱 로그에서 `Memory limit exceeded`, `Self-terminating`, `SELF-TERMINATED`에 해당하는 실제 줄을 앞뒤 문맥과 함께 남긴다.
- `ps -p PID -o pid,stat,etime,%mem,rss,args`로 관찰 중 PID와 RSS를 남기고 종료 뒤 PID 소멸과 `wait` 종료 코드를 확인한다.

## 3. Root Cause Analysis (원인 분석)

RSS가 지속적으로 증가하면 프로세스가 물리 메모리에 올려 둔 페이지가 늘어난 것이다. 이 패턴이 반복되면 처리한 데이터가 해제되지 않고 쌓이는 누수를 의심할 수 있다. RSS만으로 정확한 할당 위치를 특정하기는 어렵다. 앱의 MemoryGuard가 메모리 한도 초과와 자체 종료를 명시한 경우에 해당 로그를 종료 원인의 근거로 삼는다. 커널 OOM Killer의 개입 여부는 별도의 커널 기록으로 확인할 사항이다.

## 4. Workaround & Verification (조치 및 검증)

`CPU_MAX_OCCUPY=100`, `MULTI_THREAD_ENABLE=false`를 공통 시작 설정으로 두고 `MEMORY_LIMIT`만 바꾼다. 앱 실행 중 동일한 동작을 수행하고 종료 시간이나 관측 시간까지의 생존 여부를 기록한다.

| 실행 | MEMORY_LIMIT | 초기·최종 RSS | 종료 여부 및 경과 시간 |
| --- | ---: | --- | --- |
| Before | 50 MB | 측정 대기 | 측정 대기 |
| After | 256 MB | 측정 대기 | 측정 대기 |

한도를 높인 실행에서 더 오래 생존해도 RSS 증가가 계속되는지 함께 확인한다.
