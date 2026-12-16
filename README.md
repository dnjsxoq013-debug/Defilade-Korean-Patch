# Defilade 비공식 한국어 패치 0.13.0

[최신 설치 ZIP 다운로드](https://github.com/dnjsxoq013-debug/Defilade-Korean-Patch/releases/latest/download/DefiladeKO_InGame.zip)

0.13.0에서 진급 알림과 무전 발신자 이름, 무전 자막, 보급·사기 알림, 대기실, 툴팁과 입력 안내 번역을 추가했습니다. 0.10.0 사용자는 자동 업데이트가 켜져 있으면 게임 실행 후 다음 실행 때 새 코드가 적용됩니다.

Windows용 Defilade v0.1.238에서 DefiladeSE를 이용해 게임 UI 문구를 바꿉니다. 번역표에는 1,100개 항목이 있습니다. 게임 전체 번역률은 확인하지 않았습니다.

캠페인 전투 HUD의 자원, 예비대, 보병·기갑·시설 카드를 게임 내부에서 표시합니다. 거점 지명과 3D 안내를 추가했습니다. 자동 음역은 일부 지명에만 적용됩니다. 무전 자막과 인사 알림 일부를 번역하고 사기 적용 시작 시점을 명확히 표시합니다. 보병 명령, 분대 패널, 병사 정보와 하단 버튼의 한국어 표시를 추가했습니다. 기존 0.9.0 이하 사용자는 이번에 한 번 재설치해야 합니다. 일부 툴팁과 전장 알림은 영어로 남습니다.

## 설치

게임과 기존 OCR 번역 프로그램을 종료합니다. 배포용 DefiladeKO_InGame.zip을 풀고 Install_KO.bat을 실행한 다음 Steam에서 게임을 시작합니다. 모드 로더가 원본 오류 보고 DLL을 libsentry_orig.dll로 백업하고 대체합니다. 설치된 다른 모드와의 호환성 및 멀티플레이는 검증하지 않았습니다.

이미 [DefiladeSE](https://www.nexusmods.com/defilade/mods/3)가 설치돼 있다면 loader.gd, main.gd, mod.json, ko.json을 게임 폴더의 mods/ssm_korean 안에 넣어도 됩니다. F9 메뉴에서 한국어 모드를 끌 수 있습니다. 제거하려면 게임을 종료하고 mods/ssm_korean 폴더를 삭제합니다. 다른 모드가 없고 로더까지 지우려면 mods/DefiladeSE를 제거한 후 Steam에서 게임 파일 무결성 검사를 실행합니다.

## 자동 업데이트

v0.9.0 이하 사용자는 최신 설치 ZIP을 한 번 다시 설치하세요. 이후 게임을 시작하면 GitHub에서 번역표와 한글 모드 코드를 자동으로 확인합니다. 별도 실행 프로그램은 필요 없습니다.

- ko.json 번역표는 새 버전을 받으면 실행 중에 반영합니다.
- loader.gd는 update.json의 RSA 서명과 코드 버전을 검증합니다. 새 코드는 사용자 폴더에 저장하고 다음 게임 실행 때 적용합니다. 네트워크 오류가 나면 저장된 정상본이나 설치본을 사용합니다.
- DefiladeSE와 DLL, loader.gd 자체는 자동 갱신 대상에서 제외합니다. 모드 메뉴에는 설치 패키지 버전이 표시됩니다.
- 코드 다운로드를 끄려면 게임을 종료하고 %APPDATA%/Godot/app_userdata/Defilade 폴더에 확장자 없는 ssm_ko_disable_code_updates 파일을 만드세요. 설치본으로 되돌리려면 같은 폴더의 ssm_ko_code_0.json 및 ssm_ko_code_1.json을 별도 위치로 옮기세요.

## 제한 사항

기본 라벨과 버튼, 일부 서식 텍스트, 드롭다운 항목을 대상으로 합니다. 직접 그린 글자와 사전에 없는 문장은 영어로 남을 수 있습니다. 한글이 잘리면 화면 해상도와 해당 메뉴의 영문 문구를 함께 알려 주세요.
