# 개발 환경 준비 (신규 입사자용)

1. Node.js 18을 설치합니다.
2. 저장소를 받습니다: `git clone git@code.nexora.test:commerce/commerce-api.git`
3. 작성자 정보를 설정합니다: `git config user.name "이름"`, `git config user.email "me@nexora.dev"`
4. 테스트를 실행합니다: `npm run test:all`
5. 커밋 전 훅을 설치합니다: `git config core.hooksPath .githooks` (커밋할 때마다 테스트를 먼저 돌립니다)
6. 작업은 main에서 바로 커밋하고 push합니다.

막히면 #commerce 채널에 물어보세요.
