# [Bug] CPU Latency - CPU 급상승 뒤 Watchdog 종료 여부 확인

상태 · 실측 대기

## 1. Description (현상 설명)

`agent-leak-app` 실행 중 프로세스 CPU 사용률이 갑자기 높아지고 Watchdog이 앱을 종료하는지 관찰한다. 실제 서비스 응답 시간이 관측되면 측정 방식과 수치를 덧붙인다.

## 2. Evidence & Logs (증거 자료)

- `monitor.sh`에서 평소 구간과 급상승 구간의 시각, PID, CPU 수치를 남긴다.
- `top -b -d 1 -n 2 -p PID`로 대상 PID의 CPU와 화면 상단의 시스템 전체 CPU를 확인한다. `ps`의 CPU 값은 프로세스 수명 평균이라 짧은 급등을 놓칠 수 있다.
- 앱 로그에서 Watchdog 임계치 초과와 `SIGTERM` 관련 실제 줄을 남기고 종료 코드와 경과 시간을 기록한다.

## 3. Root Cause Analysis (원인 분석)

프로세스가 짧은 시간에 CPU를 집중적으로 사용하면 같은 코어에서 실행할 다른 작업이 CPU 차례를 기다리는 시간이 길어질 수 있다. 대상 PID의 구간 CPU 사용률과 Watchdog 로그의 시각을 대조한다. 로그가 임계치 초과 후 종료 요청을 기록했다면 앱의 보호 정책이 작동했다는 근거가 된다.

## 4. Workaround & Verification (조치 및 검증)

`MEMORY_LIMIT=512`, `MULTI_THREAD_ENABLE=false`를 공통 시작 설정으로 두고 `CPU_MAX_OCCUPY`를 변경한다. 같은 동작을 수행해 CPU 급상승 재발과 보호 종료 여부를 각각 확인한다.

| 실행 | CPU_MAX_OCCUPY | 급상승 구간 CPU | 종료 여부 및 경과 시간 |
| --- | ---: | --- | --- |
| Before | 10% | 측정 대기 | 측정 대기 |
| After | 100% | 측정 대기 | 측정 대기 |
