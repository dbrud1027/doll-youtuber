# OpenAI 이미지 생성 환경

게임 프로토타입용 이미지를 OpenAI 이미지 API(기본 모델 `gpt-image-2.6-flare`)로 만드는 도구입니다.
별도 설치 없이 Windows PowerShell + 내장 `curl.exe`만 사용합니다.

## 1. API 키 넣기 (한 번만)

PowerShell에서 실행하고, 키를 붙여넣고 Enter. 입력한 키는 화면에 보이지 않고 이 폴더의 `.env`에만 저장됩니다.

```powershell
powershell -ExecutionPolicy Bypass -File "C:\Users\Administrator\Documents\레퍼런스\image-gen\set-openai-key.ps1"
```

저장 후 키가 실제로 동작하는지 자동으로 확인합니다. 키를 바꾸고 싶으면 다시 실행하면 됩니다.
(직접 넣고 싶다면 `.env.example`을 `.env`로 복사해서 `OPENAI_API_KEY=` 뒤에 키를 적어도 됩니다.)

> 키는 채팅창에 붙여넣지 마세요. 대화 기록에 남습니다.

## 2. 이미지 만들기

```powershell
.\generate-image.ps1 -Prompt "귀여운 젤리 슬라임 캐릭터, 정면" -Name slime
.\generate-image.ps1 -Prompt "게임 아이템 아이콘: 황금 열쇠" -Background transparent -Name key
.\generate-image.ps1 -Prompt "참고 이미지 화풍으로 고양이 캐릭터" -Reference ..\화풍참고_1.png -Name cat
```

| 옵션 | 값 | 기본값 |
|---|---|---|
| `-Prompt` | 만들 이미지 설명 (필수) | |
| `-Name` | 저장 파일 이름 | 날짜_시간 |
| `-Size` | `1024x1024`, `1024x1536`(세로), `1536x1024`(가로), `auto` | `1024x1024` |
| `-Quality` | `low`, `medium`, `high`, `auto` (높을수록 비쌈) | `medium` |
| `-Background` | `auto`, `transparent`(투명 배경 스프라이트), `opaque` | `auto` |
| `-Count` | 한 번에 만들 장수 (1~10) | `1` |
| `-Reference` | 참고 이미지 경로들 (png/jpg/webp) — 화풍·캐릭터 참고 | 없음 |
| `-Model` | 모델 덮어쓰기 (`.env`의 `OPENAI_IMAGE_MODEL`보다 우선) | |

결과는 `output\` 폴더에 PNG로 저장되고, 사용한 프롬프트는 `output\prompts.log`에 기록됩니다.
