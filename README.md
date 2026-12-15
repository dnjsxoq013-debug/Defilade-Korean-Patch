# Defilade 비공식 한국어 패치 0.5.0

Windows용 Defilade v0.1.238에서 DefiladeSE를 이용해 게임 UI 문구를 바꿉니다. 번역표에는 498개 항목이 있습니다. 게임 전체 번역률은 확인하지 않았습니다.

## 설치

게임과 기존 OCR 번역 프로그램을 종료합니다. 배포용 DefiladeKO_InGame.zip을 풀고 Install_KO.bat을 실행한 다음 Steam에서 게임을 시작합니다. 모드 로더가 원본 오류 보고 DLL을 libsentry_orig.dll로 백업하고 대체합니다. 설치된 다른 모드와의 호환성 및 멀티플레이는 검증하지 않았습니다.

이미 [DefiladeSE](https://www.nexusmods.com/defilade/mods/3)가 설치돼 있다면 main.gd, mod.json, ko.json을 게임 폴더의 mods/ssm_korean 안에 넣어도 됩니다. F9 메뉴에서 한국어 모드를 끌 수 있습니다. 제거하려면 게임을 종료하고 mods/ssm_korean 폴더를 삭제합니다. 다른 모드가 없고 로더까지 지우려면 mods/DefiladeSE를 제거한 후 Steam에서 게임 파일 무결성 검사를 실행합니다.

## 번역 업데이트

게임을 시작할 때 이 저장소 main 브랜치의 ko.json을 HTTPS로 한 번 요청합니다. 번역 데이터만 받으며 실행 코드와 DLL은 갱신하지 않습니다. 네트워크 오류 시 설치본 또는 캐시를 사용합니다. 게임 화면이나 채팅은 전송하지 않습니다.

번역을 배포하려면 ko.json의 translations 항목을 수정한 다음 revision 정수를 1 이상 올려 main에 커밋합니다. schema는 1로 유지합니다. 각 키는 영어 대문자로, 값은 한국어로 입력합니다. 서식 태그는 값에 넣지 않습니다. 이전 번역으로 되돌릴 때에도 revision은 더 큰 수를 사용합니다.

## 제한 사항

기본 라벨과 버튼, 일부 서식 텍스트, 드롭다운 항목을 대상으로 합니다. 직접 그린 글자와 사전에 없는 문장은 영어로 남을 수 있습니다. 한글이 잘리면 화면 해상도와 해당 메뉴의 영문 문구를 함께 알려 주세요.
