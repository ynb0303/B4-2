# [Bug] Deadlock - 멀티스레드에서 순환 대기와 진행 정체 확인

상태 · 실측 대기

## 1. Description (현상 설명)

멀티스레드를 켠 상태에서 앱 PID가 남아 있는데 작업 로그와 진행이 멈추는지 관찰한다. 실제로 요청을 보낼 수 있는 인터페이스가 제공되면 같은 요청에 대한 응답 여부도 기록한다.

## 2. Evidence & Logs (증거 자료)

- `ps -ef | grep '[a]gent-leak-app'`이나 `ps -p PID -o pid,stat,etime,rss,args`로 PID 존재를 기록한다.
- `ps -L -p PID -o pid,tid,stat,wchan:24,etime,time,pcpu,rss,comm`을 시차를 두고 두 차례 실행해 스레드 상태와 누적 CPU 시간을 비교한다. RSS는 스레드가 공유하는 프로세스 메모리이므로 스레드별 RSS를 더하지 않는다.
- `monitor.sh`에서 CPU와 RSS가 정체된 구간을 남긴다. 앱 로그 마지막 구간에서 `WAITING` 또는 `BLOCKED` 직전의 락 획득 기록까지 확인한다.

## 3. Root Cause Analysis (원인 분석)

두 스레드에서 각각 보유한 락과 새로 기다리는 락을 로그의 스레드 이름과 함께 연결한다. A가 락 1을 가진 채 락 2를 기다리고, B가 락 2를 가진 채 락 1을 기다리면 순환 대기가 성립한다. CPU가 낮고 로그가 멈추는 현상은 대기 상태의 증거로 쓰고, 순환 대기는 보유·요청 관계가 실제 로그에 드러날 때 근거와 함께 설명한다.

## 4. Workaround & Verification (조치 및 검증)

`MEMORY_LIMIT=512`, `CPU_MAX_OCCUPY=100`을 공통 시작 설정으로 쓰고 `MULTI_THREAD_ENABLE`만 바꾼다. 동일 동작을 수행하고 Before가 정체된 시점 이후까지 After의 로그 진행 또는 응답 여부를 확인한다.

| 실행 | MULTI_THREAD_ENABLE | PID·CPU·RSS | 작업 진행 및 마지막 로그 |
| --- | --- | --- | --- |
| Before | true | 측정 대기 | 측정 대기 |
| After | false | 측정 대기 | 측정 대기 |
