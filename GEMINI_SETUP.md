# 기존 OpenAI 미로 연동을 Gemini로 변경

이 패키지는 앞서 제공한 OpenAI 연동 스크립트 5개를 적용하고 `--mock` 생성과 BFS 플레이까지 성공한 프로젝트를 대상으로 합니다. Python 3.10 이상이면 추가 패키지 설치 없이 실행할 수 있습니다.

## 1. 실행 중인 서버 종료

서버를 실행한 PowerShell에서 Ctrl+C를 누릅니다. 창은 닫지 않아도 됩니다. Godot 게임도 종료합니다.

## 2. 두 파일 교체

기존 파일을 백업한 뒤 아래 두 파일을 교체합니다.

| 패키지의 파일 | 기존 프로젝트에 넣을 위치 |
|---|---|
| `server/maze_server.py` | `project.godot`와 같은 폴더의 `server/maze_server.py` |
| `godot/scripts/main.gd` | 기존 `scripts/main.gd` |

`main.gd`는 성공 안내를 Gemini로 표시하도록 수정했습니다. 나머지 4개 연동 스크립트와 기존 게임 코드는 유지합니다. `godot` 폴더 자체를 프로젝트에 넣지 않습니다.

새 `tests/test_server.py`도 기존 `tests/test_server.py`에 덮어쓰면 자동 테스트를 실행할 수 있습니다. `tests/valid_maze.txt`는 이전과 같은 고정 미로입니다. `--mock` 테스트를 위해 유지하세요.

## 3. Gemini API 키 준비

[Google AI Studio API 키](https://aistudio.google.com/api-keys)에 Google 계정으로 로그인합니다.

키가 이미 있으면 해당 프로젝트의 키를 사용합니다. 새 키가 필요하면 Create API key / API 키 만들기를 누르고, 한도를 확인했던 **My First Project**를 선택합니다. 표시되는 프로젝트 이름이 다르면 본인이 무료 한도를 확인한 프로젝트를 선택하세요. API 키는 특정 모델 전용으로 발급되는 것이 아니며, 모델은 서버 환경변수로 선택합니다.

프로젝트가 **무료 등급**인지 확인하세요. 무료 사용을 원하면 유료 업그레이드나 결제 연결을 진행하지 않습니다. 유료 프로젝트에서 호출하면 같은 모델도 유료 등급 가격이 적용될 수 있습니다. 키는 채팅·스크린샷·GitHub에 공개하지 않습니다.

공식 키 안내: https://ai.google.dev/gemini-api/docs/api-key

## 4. 프로젝트 폴더에서 PowerShell 열기

탐색기에서 `project.godot`가 있는 폴더를 열고 주소창에 `powershell`을 입력한 뒤 Enter를 누릅니다. 앞서 사용했던 PowerShell이 이 폴더에 있다면 그대로 사용해도 됩니다.

먼저 다음 명령을 입력합니다.

```powershell
$env:GEMINI_API_KEY = [System.Net.NetworkCredential]::new("", (Read-Host "Gemini API key" -AsSecureString)).Password
```

입력 요청이 나오면 Google에서 복사한 키를 붙여 넣고 Enter를 누릅니다. 입력 내용이 화면에 가려지는 것은 정상입니다. OpenAI 키를 넣으면 안 됩니다.

다음 두 명령을 순서대로 실행합니다.

```powershell
$env:GEMINI_MAZE_MODEL = "gemini-3.5-flash-lite"
py server/maze_server.py
```

`--mock`을 붙이지 않습니다. 서버 출력에서 다음 내용을 확인합니다.

```text
source=gemini | model=gemini-3.5-flash-lite
```

키 환경변수는 현재 PowerShell 세션에만 설정됩니다. 창을 닫고 다음에 다시 실행하면 키 설정 명령도 다시 실행하세요. 서버는 OpenAI 키나 OpenAI 모델 설정을 사용하지 않습니다.

## 5. Godot에서 실제 생성

PowerShell 서버 창을 열어 둔 상태로 Godot에서 F5로 게임을 실행합니다.

1. AI 미로 생성 클릭
2. 생성·검사 대기
3. **Gemini 미로 생성 및 검사 완료!** 확인
4. 게임 시작 클릭
5. 직접 이동 또는 B 키 BFS 탐색으로 클리어 확인

검사에 실패하면 결과를 저장하지 않고 오류를 표시합니다. 미로 크기, 기호, 열쇠·문, 함정 회피 경로, 복수 탈출 경로 검사는 기존 서버와 동일합니다. 모델이 반환한 미로를 사용하며 절차적 생성 미로로 자동 대체하지 않습니다.

## 6. 무료 한도

첨부한 무료 등급 화면에서 Gemini 3.5 Flash Lite의 한도는 RPM 15 / TPM 250,000 / RPD 500입니다. 한도는 바뀔 수 있으므로 AI Studio의 현재 표시를 기준으로 사용하세요.

버튼 한 번에 최대 2회 호출합니다. 첫 생성이 검사에서 탈락하면 한 번 더 요청합니다. 따라서 50번의 생성 시도는 50~100회 모델 호출을 사용할 수 있습니다. 검사 실패도 이미 수행된 모델 호출은 무료 요청 한도를 사용할 수 있습니다. 승인된 미로 50개가 만들어진다는 보장은 아닙니다.

한 번에 여러 번 누르지 말고 생성 결과를 기다리세요. HTTP 429 한도 오류는 자동 반복 호출하지 않으며, 분당 한도라면 잠시 기다리고 일일 한도라면 재설정 이후 다시 요청합니다. 현재 재생성 요청은 첫 요청 직후 진행하므로 이것도 RPM에 포함됩니다.

Gemini는 일부 모델의 무료 등급 입력·출력을 무료로 제공하지만 무료 등급에 대한 정책과 한도는 Google이 관리합니다. 코드가 프로젝트의 결제 설정을 변경하거나 유료 프로젝트의 비용을 차단하지는 않습니다.

공식 가격: https://ai.google.dev/gemini-api/docs/pricing
공식 한도: https://ai.google.dev/gemini-api/docs/rate-limits?hl=ko

## 7. 오류 확인

| 오류 | 확인 사항 |
|---|---|
| GEMINI_API_KEY 환경변수 필요 | 키를 입력한 동일한 PowerShell에서 서버 실행 |
| API 키/권한 오류 | Gemini 키인지, 키가 연결된 프로젝트와 사용 권한이 올바른지 확인 |
| 모델 찾기 실패 | `gemini-3.5-flash-lite` 철자와 프로젝트의 모델 사용 가능 여부 확인 |
| 요청 한도 초과 | RPM·TPM·RPD 확인 후 기다린 뒤 재시도 |
| 연결 실패 | Python 서버 실행, 인터넷 연결 확인 |
| JSON/경로/기호 검사 실패 | 모델 생성물이 기준에 맞지 않은 상태; 기존 미로는 유지됨 |
| 포트 사용 중 | 이전 Python 서버를 Ctrl+C로 종료 |
| OpenAI 완료 메시지 표시 | 새 `scripts/main.gd`가 적용됐는지 확인 |
| 연동 테스트 완료 표시 | `--mock`으로 실행한 상태; 실제 AI 생성에는 제거 |

## 8. 테스트 결과와 한계

```powershell
py -m unittest discover -s tests -v
```

17개 테스트가 통과했습니다. Gemini Interactions API의 요청 주소·키 헤더·JSON 응답 처리, 한도 오류, 형식 오류, 미로 검사, 재생성 횟수 제한, 로컬 HTTP 동작을 모의 응답으로 확인했습니다.

Godot 4.5.1 headless에서 기존 게임 코드와 연결해 저장·선택·BFS 36걸음 클리어 및 잘못된 미로/API 오류/서버 미실행 시 기존 미로 유지와 버튼 복구를 확인했습니다.

실제 Gemini API 키가 없어 Google 서버에 실제 호출하지 않았습니다. 따라서 계정별 모델 권한과 실제 미로 생성 성공률·시간은 위 과정을 적용한 뒤 확인해야 합니다. 공식 REST Interactions API 및 Structured Outputs 형식을 사용했습니다.

공식 생성 문서: https://ai.google.dev/gemini-api/docs/get-started
공식 JSON 문서: https://ai.google.dev/gemini-api/docs/structured-output
