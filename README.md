# B4-2 리눅스 시스템 장애 분석

제공 프로그램 `agent-leak-app`에서 메모리 보호 종료, CPU 과점유 보호 종료, 교착상태를 진단하는 미션입니다. 2026년 12월 6일 기준으로 실행 절차와 문서를 준비했습니다. 제공 ZIP이 필요해 실제 실행 결과는 수집 대기 중입니다.

- [필수 요구사항 체크리스트](CHECKLIST.md)
- [OOM Crash 보고서 초안](reports/oom.md)
- [CPU Latency 보고서 초안](reports/cpu.md)
- [Deadlock 보고서 초안](reports/deadlock.md)
- [1대1 발표 대본](PRESENTATION.md)

## 실험 준비

제공 ZIP을 격리된 리눅스 환경에 풀고, `uname -m`에 맞는 바이너리 경로를 사용합니다. `x86_64`이면 x86, `aarch64`이면 arm64입니다. 아래를 일반 사용자로 실행합니다. 포트 15034는 매 실행 전에 비어 있어야 합니다. `ss -ltn 'sport = :15034'`로 확인합니다.

```bash
id -u
export AGENT_HOME="$(mktemp -d)"
export AGENT_PORT=15034
export AGENT_UPLOAD_DIR="$AGENT_HOME/upload_files"
export AGENT_KEY_PATH="$AGENT_HOME/api_keys"
export AGENT_LOG_DIR="$AGENT_HOME/logs"
mkdir -p "$AGENT_UPLOAD_DIR" "$AGENT_KEY_PATH" "$AGENT_LOG_DIR"
printf '%s\n' 'agent_api_key_test' > "$AGENT_KEY_PATH/secret.key"
export APP=/absolute/path/to/agent-leak-app
chmod u+x "$APP"
```

`APP`의 예시 경로를 실제 경로로 바꿉니다. 각 보고서의 Before·After 설정을 적용하고 같은 동작과 관측 조건을 사용합니다. 다른 보호 정책이 먼저 작동하면 그 결과와 설정값을 기록하고 대상 장애를 관찰할 수 있는 조건을 다시 확인합니다.

## 실행과 증거 수집

저장소 루트에서 실행합니다. `run`은 실행마다 고유한 디렉터리입니다. 기동 로그에서 실제 앱 PID를 확인하고, 자식 프로세스가 앱 본체인 경우 관제 대상 PID를 그 값으로 지정합니다.

```bash
run="$(mktemp -d "$AGENT_HOME/run.XXXXXX")"
export AGENT_LOG_DIR="$run"
"$APP" > "$run/console.log" 2>&1 &
pid=$!
start=$SECONDS
./monitor.sh "$pid" > "$run/monitor.log" &
monitor_pid=$!
ps -p "$pid" -o pid,ppid,stat,etime,%cpu,%mem,rss,args
tail -n 20 "$run/console.log"
```

실행 중 다른 터미널에서 PID와 로그 경로를 확인해 필요할 때 `top -b -d 1 -n 2 -p PID` 또는 `ps -L -p PID -o pid,tid,stat,wchan:24,etime,time,pcpu,rss,comm`을 실행합니다. CPU는 `top` 두 번째 화면이나 관제 로그의 구간값을 봅니다. 데드락은 같은 PID로 일정 간격을 두고 두 번 확인합니다.

자연 종료를 관찰하는 실행은 아래로 종료 코드와 경과 시간을 기록합니다. 정해 둔 관측 시간까지 살아 있으면 먼저 생존 증거를 저장하고 `kill -TERM "$pid"`로 직접 종료한 시각을 기록합니다. 직접 종료와 보호 정책에 의한 자동 종료는 기록에서 구분합니다. 이전 프로세스와 관제가 정리되고 포트가 해제된 뒤 다음 실행을 시작합니다.

```bash
wait "$pid"
status=$?
printf 'exit=%s elapsed_s=%s\n' "$status" "$((SECONDS - start))" | tee "$run/result.log"
wait "$monitor_pid"
```

관제는 RSS를 KiB 단위로 기록하고, 프로세스가 1초 동안 소비한 CPU 시간을 한 논리 코어 기준 퍼센트로 표시합니다. 여러 스레드가 동시에 동작하면 100%를 넘을 수 있습니다. 첫 표본의 CPU는 비교할 직전 값이 없어서 `NA`입니다.
