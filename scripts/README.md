# Godot에서 OpenAI로 미로 생성하기

게임 메뉴에서 **AI 미로 생성**을 누르면 Python 서버가 OpenAI에 21×21 미로를 요청합니다. 서버가 규칙과 경로를 검사한 뒤 Godot에서도 기존 미로 검사를 통과한 결과만 TXT로 저장·등록·선택합니다. 이후 **게임 시작**을 누르면 플레이합니다.

정상 생성 모드에서는 OpenAI가 반환한 미로를 사용합니다. 미로 생성 모델을 직접 학습할 필요가 없습니다. 기본 모델은 `gpt-4.1-mini`이고 Responses API의 Structured Outputs를 사용합니다. JSON 형식 제한과 별개로 실제 경로는 코드로 검사합니다.

## 1. 적용 파일

GitHub `kumohyunho/AI_Project_Level_1`의 `e31ae9e4ecf2571540aa2560b52e552d120c62d4` 기준입니다. 기존 프로젝트를 백업한 뒤 압축 파일의 `godot/scripts/`에 있는 아래 파일을 프로젝트의 `scripts/`에 복사하세요.

| 파일 | 작업 | 역할 |
|---|---|---|
| `ai_maze_client.gd` | 새로 추가 | 로컬 서버에 HTTP 요청, 응답 형식·검증 정보 확인 |
| `maze_creation_manager.gd` | 기존 파일 교체 | AI 요청 → 기존 검사 → TXT 저장·등록·선택 |
| `game_manager.gd` | 기존 파일 교체 | 생성 결과를 `await`로 전달 |
| `main.gd` | 기존 파일 교체 | 버튼 처리, 대기 안내, 성공·실패 안내 |
| `ui_manager.gd` | 기존 파일 교체 | AI 버튼 표시, 생성 중 메뉴 조작·중복 요청 차단 |

기존 `maze_validator.gd`, BFS, 이동, 기록, 저장·이어하기, TXT 파일 관리 코드는 그대로 사용합니다. 기존 `maze_generator.gd`는 이 버튼에서 호출되지 않습니다. 이전 자체 학습 모델 파일도 이 연동에는 필요하지 않습니다.

`server/maze_server.py`는 Python 서버 실행용입니다. 압축을 푼 폴더에 두고 실행하면 됩니다. Godot 스크립트에 API 키를 넣지 마세요.

## 2. API 키 없이 연결부터 확인

Python 3.10 이상을 설치하세요. 추가 패키지 설치는 필요 없습니다. 압축을 푼 폴더에서 PowerShell을 열고 다음을 실행합니다.

```powershell
py server/maze_server.py --mock
```

터미널 창을 열어 둔 채 Godot에서 게임을 실행하고 **AI 미로 생성**을 누르세요. `연동 테스트 완료 (고정 미로 / 실제 AI 호출 없음)`이 표시되면 연결·검사·저장이 정상입니다. 게임 시작과 B 키 탐색도 확인하세요.

`--mock`은 `tests/valid_maze.txt`를 반환하는 명시적인 테스트 모드입니다. 실제 AI 생성이나 API 사용 요금은 발생하지 않습니다. 정상 모드가 실패했을 때 이 테스트 미로로 자동 대체하지 않습니다.

## 3. 실제 AI 생성 실행

테스트 서버를 Ctrl+C로 종료합니다. [OpenAI API 키 관리](https://platform.openai.com/api-keys)에서 본인의 API 키를 준비하고 API 사용 가능 상태와 결제를 확인하세요. 키는 채팅이나 GitHub에 올리지 말고 아래 입력창에만 입력하세요.

압축을 푼 폴더의 PowerShell에서 실행합니다. 키 입력은 화면에 가려지고 환경변수는 이 터미널 세션에 설정됩니다.

```powershell
$env:OPENAI_API_KEY = [System.Net.NetworkCredential]::new("", (Read-Host "OpenAI API key" -AsSecureString)).Password
$env:OPENAI_MAZE_MODEL = "gpt-4.1-mini"
py server/maze_server.py
```

이 서버를 실행한 상태에서 게임의 **AI 미로 생성**을 누릅니다. `OpenAI 미로 생성 및 검사 완료!`가 표시되면 **게임 시작**을 누르세요. 생성된 TXT는 기존 방식대로 `user://generated_maps/generated_N.txt`에 저장됩니다. 새로 실행한 게임에서도 목록에 등록됩니다.

이 구현은 API 키 방식이므로 API 사용량에 따른 요금이 발생합니다. 버튼 한 번에 최대 두 번 모델을 호출할 수 있습니다. [공식 가격](https://developers.openai.com/api/docs/pricing)을 확인하세요.

다른 모델을 사용하려면 Structured Outputs 및 Responses API를 지원하고 본인 계정에 사용 권한이 있는 모델 이름으로 `OPENAI_MAZE_MODEL`을 변경합니다. 모델별 생성 품질·지연·가격은 별도로 확인해야 합니다.

macOS/Linux에서는 `python3 server/maze_server.py`를 사용하고 실행한 터미널에 `OPENAI_API_KEY`와 필요한 경우 `OPENAI_MAZE_MODEL`을 설정합니다.

## 4. 미로 승인 기준

이번 AI 생성 기능의 크기·기호 개수는 아래와 같이 정했습니다. 원래 과제의 최소 크기 10×10 이상을 충족하는 21×21 설정입니다. 함정의 정확한 개수와 복수 경로는 이번 생성 정책입니다.

| 항목 | 검사 내용 |
|---|---|
| 크기 | 21행 × 21열, 모든 행 길이 동일 |
| 기호 | `# . S E K D T R`만 허용 |
| 위치 개수 | S·E·K·D 각각 1개, T 3개, R 2개 |
| 경계 | 외곽 전체 벽 |
| 열쇠와 문 | K를 얻은 상태만 D 통과 가능; 열쇠 없이 E 도달 불가 |
| 함정 | R 진입 시 시작점으로 복귀하고 열쇠 유지; T는 이동 점수 +5 |
| 안전한 탈출 | T·R을 피하고 K를 얻어 E에 도달하는 경로 존재 |
| 복수 경로 | 안전 경로의 통로를 하나 막아도 다른 유효 탈출 경로 존재 |
| 실제 S→E 갈림길 | 열쇠를 찾는 샛길의 순환만으로 통과하지 않도록 물리적 S→E 통로에도 우회 경로 검사 |
| 경로 길이 | 기본 안전 경로 300걸음 이하 |
| Godot 재검사 | 저장 전 기존 `maze_validator.gd`의 형식·도달 가능성 검사 통과 |

BFS 검사는 `(위치, 열쇠 보유 여부)`를 상태로 사용합니다. 경로 한 칸의 간선을 제외한 상태로 탐색을 반복해 대체 경로를 찾습니다. 길이 제한은 현재 BFS 자동 이동 간격을 고려한 여유 제한이며 사람이 제한 시간 안에 클리어할 수 있다는 보장은 아닙니다.

AI 결과가 검사에서 탈락하면 오류 내용을 전달해 한 번 더 생성합니다. 두 번 모두 실패하면 오류를 표시하고 저장·등록·선택을 하지 않습니다. API 인증·통신·사용 한도 오류는 추가 호출 없이 표시합니다. 생성 중에는 게임 시작·미로 선택 등 메뉴 조작이 잠시 비활성화되고 완료나 실패 후 다시 활성화됩니다.

## 5. 문제 해결

| 표시/상황 | 확인할 내용 |
|---|---|
| 서버 연결 실패 | Python 서버가 실행 중인지, `http://127.0.0.1:8765/health`에 접속되는지 확인 |
| API 키 환경변수 필요 | 키를 설정한 동일한 터미널에서 서버 실행 |
| API 키 인증 실패 | 유효한 API 키인지 확인 |
| 사용 한도·크레딧 오류 | OpenAI API 계정의 사용 가능 잔액과 한도 확인 |
| 모델 권한·요청 형식 오류 | 모델 이름과 계정 사용 권한 확인 |
| 경로·열쇠 검사 실패 | 생성물이 조건을 충족하지 못한 상태; 저장되지 않으며 다시 요청 가능 |
| 8765 포트 사용 중 | 이전 서버를 종료하거나 서버의 `--port` 및 `ai_maze_client.gd`의 주소를 함께 변경 |

현재 서버는 게임과 같은 PC의 `127.0.0.1`에서만 동작하는 데스크톱 시연용입니다. 다른 사용자에게 게임을 배포하려면 인증·사용량 제한을 갖춘 별도 서버를 두는 구조가 필요합니다.

## 6. 확인 결과와 한계

Python 자동 테스트 실행:

```powershell
py -m unittest discover -s tests -v
```

14개 테스트가 통과했습니다. 단일 경로·문 우회·도달 불가능한 열쇠·잘못된 형식 거부, 재생성 횟수 제한, API 오류, HTTP 성공/실패/중복 요청을 확인했습니다.

Godot 4.5.1 headless 환경에서 현재 GitHub 코드와 결합해 확인했습니다. 테스트 미로를 HTTP로 받아 TXT로 저장하고 등록·선택하는 과정, 버튼 복구, 잘못된 미로/API 오류/서버 미실행 시 기존 미로 유지가 통과했습니다. 생성 결과를 현재 게임의 BFS와 이동 처리로 재생해 열쇠 획득 후 36걸음으로 실제 클리어했습니다.

실제 OpenAI 호출은 API 키가 없어 실행하지 않았습니다. 따라서 실제 모델의 생성 성공률·생성 시간·계정별 권한은 아직 검증되지 않았습니다. 위 3번을 적용한 뒤 실제 호출 확인이 필요합니다. UI 화면의 배치도 본인 Godot 환경에서 확인하세요.

공식 문서: [Responses API Structured Outputs](https://developers.openai.com/api/docs/guides/structured-outputs), [GPT-4.1 mini](https://developers.openai.com/api/docs/models/gpt-4.1-mini).
