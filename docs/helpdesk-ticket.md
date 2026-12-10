# 문의·신고 접수와 백오피스 처리

상태: 구현 전 명세(초안) · 작성일: 2026-12-10

웹앱의 문의·신고는 현재 운영 메일함으로만 전달된다. 이 문서는 문의·신고를 자체 DB에 저장하고 백오피스에서 조회·처리하도록 점진적으로 이관하는 범위, 유즈케이스, 데이터 모델과 단계를 정의한다. 구현 완료를 의미하지 않는다. `확인 필요`로 표시한 항목은 사용자 결정 전이다.

## 현재 확인된 구현

- 웹(`seesaw-web-v2/components/layout/global-shell.tsx`): 푸터의 `신고`·`문의` 버튼이 모달을 연다. 로그인하지 않으면 네이버 로그인으로 보낸다. 이메일 칸은 로그인 계정 이메일로 채워지며 수정할 수 없다.
  - 신고: 사유 라디오(`음란성 또는 청소년에게 부적합한 내용`, `부적합한 스팸성 내용`, `기타`)를 `title`로, 상세내용을 `content`로 보낸다. 신고 대상(게시글·댓글)은 전달하지 않는다.
  - 문의: 제목과 본문을 보낸다.
  - 성공 시 "회신은 {이메일} 주소로 발송됩니다"를 안내한다. 회신은 운영자가 메일로 수동 발송한다.
- API(`MailApiController`): `POST /api/mail/send-to-report`, `POST /api/mail/send-to-helpdesk`. 요청은 `SendMailRequest(siteId, title, content)`이며 인증과 대상 사이트의 `ROLE_USER` 또는 `ROLE_MANAGER` 매핑이 필요하다.
- 서비스(`DefaultReportService`, `DefaultHelpdeskService`): 사이트를 조회하고 `[신고|문의][사이트명] 제목` 메일을 사용자 이메일을 발신자로 하여 `spring.mail.username` 주소에 보낸다. 템플릿은 `mail/send_to_report.html`, `mail/send_to_helpdesk.html`이다. 운영(`prod`)은 `JavaMailService`, 그 외 프로필은 `ConsoleMailService`가 처리한다.
- 메일은 `@Transactional` 메서드 안에서 동기 발송된다. 메일 발송이 실패하면 요청 전체가 실패하고 내용은 어디에도 남지 않는다.
- 발송 후 `ReportCreatedEvent`, `InquiryCreatedEvent`를 발행하지만 이를 수신하는 리스너가 없다. `NotificationApplicationService.createForReport/createForInquiry`(사이트 관리자 인앱 알림)는 호출되지 않는다. `NotificationType.REPORT_CREATED/INQUIRY_CREATED`, `NotificationTargetType.REPORT/INQUIRY`는 이미 정의되어 있다.
- 문의·신고를 저장하는 테이블, 백오피스 화면, 사용자 본인 문의 내역은 없다.

## 목표와 범위

**핵심 범위**

1. 접수된 문의·신고를 사이트별로 DB에 저장한다. 저장이 원본이고 메일은 보조 알림이다.
2. 백오피스에서 사이트 운영진이 문의·신고 목록과 상세를 조회한다.
3. 백오피스에서 처리 상태를 바꾸고 처리 메모를 남기며, 상태 변경 이력을 남긴다.
4. 백오피스 처리가 자리 잡으면 메일 알림을 중단한다.

**후속 범위(이번 마일스톤 제외)**

- 백오피스에서 답변 작성 및 답변 메일 발송(현재처럼 메일함에서 수동 회신)
- 신고 대상(게시글·댓글) 연결과 대상 콘텐츠 바로가기·숨김 조치
- 웹앱의 "내 문의 내역" 조회
- 사이트 관리자 인앱·웹 푸시 알림 연결(미사용 이벤트 리스너 연결)
- 첨부파일, 담당자 배정, 검색·통계, 기존 메일함 데이터 이관
- 비로그인 문의

## 액터

- **사이트 사용자**: 사이트에 `ROLE_USER` 또는 `ROLE_MANAGER`로 매핑된 로그인 사용자. 웹앱에서 문의·신고를 접수한다.
- **사이트 운영진**: 대상 사이트의 `ROLE_MANAGER`. 백오피스에서 해당 사이트의 문의·신고를 조회·처리한다. `ROLE_STAFF` 포함 여부는 확인 필요.
- **시스템 관리자**: `tb_system_administrator` 계정. 모든 사이트의 문의·신고를 조회·처리한다.
- **운영 메일함**: `spring.mail.username`. 이관 기간 동안 알림 메일을 받는다.

## 유즈케이스

### UC-T01 문의 접수

**주체:** 사이트 사용자
**전제:** 로그인했고 대상 사이트에 매핑되어 있다.
**기본 흐름:** 문의 모달에서 제목·본문 입력 → API가 인증·사이트 권한·입력을 검증 → 문의를 `RECEIVED` 상태로 저장 → 커밋 후 운영 메일함에 알림 메일 발송(이관 단계 동안) → 접수 완료 안내.
**예외:** 권한이 없으면 거부한다. 입력이 유효하지 않으면 저장하지 않는다. 메일 발송 실패는 접수 결과에 영향을 주지 않고 로그로 남긴다(확인 필요: 결정 D3).

### UC-T02 신고 접수

**주체:** 사이트 사용자
**흐름:** UC-T01과 같다. 신고 사유를 함께 저장한다. 신고 대상은 이번 범위에서 받지 않는다.

### UC-T03 문의·신고 목록 조회

**주체:** 사이트 운영진, 시스템 관리자
**기본 흐름:** 백오피스에서 사이트 선택 → 문의·신고 메뉴 진입 → 서버가 대상 사이트 권한 확인 → 유형(문의/신고)·상태로 필터링한 목록을 접수일 내림차순으로 페이지 조회. 목록은 유형, 제목(신고는 사유), 작성자, 상태, 접수일을 표시한다.
**예외:** 권한이 없으면 거부한다. 다른 사이트의 문의·신고는 보이지 않는다.

### UC-T04 문의·신고 상세 조회

**주체:** 사이트 운영진, 시스템 관리자
**흐름:** 목록에서 항목 선택 → 서버가 항목의 사이트와 권한을 확인 → 본문, 회신 이메일, 작성자, 접수일, 현재 상태, 처리 이력을 표시한다. 회신은 표시된 이메일로 메일 클라이언트에서 수동으로 한다.

### UC-T05 처리 상태 변경

**주체:** 사이트 운영진, 시스템 관리자
**기본 흐름:** 상세에서 다음 상태와 처리 메모 입력 → 서버가 권한과 허용된 상태 전이를 검증 → 상태 변경과 이력 1건을 한 트랜잭션으로 저장 → 상세 갱신.
**예외:** 허용되지 않는 전이는 거부한다. 동시 변경은 낙관적 락(`version`)으로 충돌을 알린다.

### UC-T06 메일 알림 종료

**주체:** 서비스 운영자(사용자)
**흐름:** 백오피스 처리가 정착된 것을 확인 → 메일 발송 코드와 템플릿을 제거하고 배포 → 이후 접수는 DB에만 저장된다.

## 상태 모델

```mermaid
stateDiagram-v2
    [*] --> RECEIVED: 접수
    RECEIVED --> IN_PROGRESS: 처리 시작
    RECEIVED --> RESOLVED: 바로 완료
    IN_PROGRESS --> RESOLVED: 처리 완료
    RESOLVED --> IN_PROGRESS: 재처리
```

- `RECEIVED` 접수, `IN_PROGRESS` 처리 중, `RESOLVED` 처리 완료.
- 신고를 조치 없이 종료하는 `DISMISSED`(반려)를 둘지는 확인 필요(결정 D4). 두지 않으면 `RESOLVED`와 메모로 구분한다.

## 데이터 모델

문의와 신고는 입력·처리 흐름이 같으므로 한 테이블에 `type`으로 구분한다(결정 D1). 처리 이력은 별도 테이블에 쌓는다.

```mermaid
erDiagram
    tb_site ||--o{ tb_helpdesk_ticket : "사이트별 접수"
    tb_user |o--o{ tb_helpdesk_ticket : "작성자"
    tb_helpdesk_ticket ||--o{ tb_helpdesk_ticket_history : "처리 이력"
    tb_helpdesk_ticket {
        varchar id PK
        varchar site_id FK
        varchar user_id FK
        varchar type
        varchar title
        text content
        varchar reply_email
        varchar status
    }
    tb_helpdesk_ticket_history {
        varchar id PK
        varchar ticket_id FK
        varchar from_status
        varchar to_status
        text memo
    }
```

### `tb_helpdesk_ticket` 문의·신고

| 컬럼 | 타입 | 제약 | 설명 |
|---|---|---|---|
| `id` | varchar(36) | PK | UUID |
| `site_id` | varchar(36) | NOT NULL, FK `tb_site` | 접수 사이트 |
| `user_id` | varchar(36) | NULL, FK `tb_user` | 작성자. 계정 삭제 시 처리는 결정 D5 |
| `type` | varchar(16) | NOT NULL, `INQUIRY`/`REPORT` | 유형 |
| `title` | varchar(255) | NOT NULL | 문의 제목 또는 신고 사유 |
| `content` | text | NOT NULL | 본문 |
| `reply_email` | varchar(255) | NOT NULL | 접수 시점의 회신 이메일 스냅샷 |
| `status` | varchar(16) | NOT NULL, 기본 `RECEIVED` | 처리 상태 |
| 감사 컬럼 | | | `BaseEntity` 공통(`created_*`, `last_modified_*`, `version`) |

- 인덱스: `(site_id, created_date)`, `(site_id, type, status)`.
- 신고 사유는 현재 웹이 보내는 문구를 그대로 `title`에 저장한다. 사유를 코드로 정규화할지는 결정 D2.
- 회신 이메일은 계정 이메일이 바뀌어도 접수 당시 안내한 주소를 보존하기 위해 스냅샷으로 둔다.
- 접수 시각과 작성 IP는 `created_date`, `created_ip`를 사용한다.

### `tb_helpdesk_ticket_history` 처리 이력

| 컬럼 | 타입 | 제약 | 설명 |
|---|---|---|---|
| `id` | varchar(36) | PK | UUID |
| `ticket_id` | varchar(36) | NOT NULL, FK, `ON DELETE CASCADE` | 대상 문의·신고 |
| `from_status` | varchar(16) | NOT NULL | 변경 전 상태 |
| `to_status` | varchar(16) | NOT NULL | 변경 후 상태 |
| `memo` | text | NULL | 처리 메모(내부용, 사용자에게 노출하지 않음) |
| 감사 컬럼 | | | 처리자와 처리 시각은 `created_by`, `created_date` |

- 접수 자체는 이력에 넣지 않는다. 접수 정보는 본 테이블의 감사 컬럼이 담는다.
- 이력은 추가만 하고 수정·삭제 API를 두지 않는다.

DDL 초안은 `docs/sql/helpdesk-ticket.sql`에 둔다. DB 반영은 사용자가 직접 실행한다.

## 패키지와 API

- core: `kr.me.seesaw.core.domain.helpdesk`(`HelpdeskTicket`, `HelpdeskTicketType`, `HelpdeskTicketStatus`, `HelpdeskTicketHistory`, Repository, `persistence`).
- api 접수: 기존 `POST /api/mail/send-to-report`, `/api/mail/send-to-helpdesk` 계약을 유지하고 내부에서 저장을 먼저 수행한다. 웹앱은 1단계에서 수정하지 않는다. 경로를 `/api/helpdesk/...`처럼 정리하는 것은 메일 제거 단계 이후 후속으로 검토한다.
- api 백오피스(`kr.me.seesaw.api.helpdesk`):
  - `GET /api/backoffice/sites/{siteId}/helpdesk-tickets?type=&status=&page=&size=`
  - `GET /api/backoffice/sites/{siteId}/helpdesk-tickets/{ticketId}` (이력 포함)
  - `POST /api/backoffice/sites/{siteId}/helpdesk-tickets/{ticketId}/status` (`status`, `memo`)
  - 인가: `@siteAuthorizationService.hasManagerRoleForSite(#siteId)` 또는 시스템 관리자. `ticketId`가 `siteId`에 속하는지 서버에서 확인한다.
- console: 사이트 워크스페이스에 `문의·신고` 메뉴, 목록·상세·상태 변경 화면.

## 점진 이관 단계

| 단계 | 내용 | 메일 | 웹앱 변경 | 완료 기준 |
|---|---|---|---|---|
| 0 | 명세·DDL 확정 | 유지 | 없음 | 이 문서의 결정 사항 확정, 사용자 DDL 실행 |
| 1 | 접수 시 DB 저장 + 메일 병행 | 유지(커밋 후 발송) | 없음 | 운영에서 접수 건이 DB와 메일 양쪽에 남음 |
| 2 | 백오피스 목록·상세 조회 | 유지 | 없음 | 운영진이 백오피스에서 접수 건을 확인 |
| 3 | 백오피스 상태 변경·처리 이력 | 유지 | 없음 | 운영진이 백오피스로 처리 |
| 4 | 메일 알림 중단 | 제거 | 없음 | 메일 코드·템플릿 제거 후 접수는 DB에만 저장 |

- 1단계는 저장 트랜잭션이 커밋된 뒤 메일을 보낸다(`@TransactionalEventListener(AFTER_COMMIT)` 등). 메일 실패가 저장을 롤백하지 않는다.
- 1단계 이전에 메일로만 받은 과거 건은 DB로 옮기지 않는다.
- 4단계 시점은 사용자가 운영 상황을 보고 정한다. 그때 기존 미사용 `ReportCreatedEvent`, `InquiryCreatedEvent`도 정리하거나 인앱 알림 후속 이슈에 넘긴다.

## 결정 사항(확인 필요)

- **D1 테이블 구성:** 한 테이블 + `type`(권장) / 문의·신고 별도 테이블. 이름 `tb_helpdesk_ticket`은 기존 `HelpdeskService` 명명을 따른 안이다.
- **D2 신고 사유 저장:** 현재 문구 그대로 `title`에 저장(권장, 웹 변경 없음) / 사유 코드 컬럼 추가(웹 변경 필요).
- **D3 메일 실패 처리:** 저장 성공이면 접수 성공, 메일 실패는 로그(권장) / 현재처럼 요청 실패.
- **D4 반려 상태:** 3상태(권장) / `DISMISSED` 추가.
- **D5 계정 삭제·사이트 삭제:** 계정 삭제 시 `user_id`를 `NULL`로 두고 문의는 보존(권장) / 함께 삭제. 사이트 삭제(UC-05)는 문의·신고를 남은 콘텐츠로 보고 삭제를 막을지, 함께 삭제할지 결정이 필요하다. 개인정보 보존 기간도 함께 정한다.
- **D6 처리 권한:** `ROLE_MANAGER`와 시스템 관리자(권장) / `ROLE_STAFF` 포함.

## 하위 이슈 분해

마일스톤: **문의·신고 DB 이관과 백오피스 처리**

| # | 제목 | 모듈 | 단계 | 우선순위 | 크기 |
|---|---|---|---|---|---|
| 1 | [기능] 문의·신고 도메인 엔티티와 DDL | core | 0~1 | P1 | S |
| 2 | [기능] 문의·신고 접수 시 DB 저장과 커밋 후 메일 병행 | api | 1 | P1 | S |
| 3 | [기능] 백오피스 문의·신고 목록·상세 조회 API | api | 2 | P2 | S |
| 4 | [기능] 백오피스 문의·신고 목록·상세 화면 | console | 2 | P2 | M |
| 5 | [기능] 문의·신고 처리 상태 변경과 이력 API | api | 3 | P2 | S |
| 6 | [기능] 백오피스 문의·신고 처리 화면 | console | 3 | P2 | S |
| 7 | [기능] 문의·신고 메일 알림 제거 | api | 4 | P4 | XS |

선후 관계: 1 → 2 → 3 → 4, 3 → 5 → 6, 6 → 7. 후속 범위 항목은 필요할 때 별도 이슈로 만든다.

## 검증 기준

- 접수: 저장 후 메일 실패에도 레코드가 남는다. 권한 없는 사이트 접수는 저장되지 않는다. 회신 이메일 스냅샷이 저장된다.
- 조회: 다른 사이트의 운영진은 목록·상세 모두 접근할 수 없다. 다른 사이트의 `ticketId`를 `siteId` 경로로 조회할 수 없다.
- 처리: 허용되지 않는 전이 거부, 상태와 이력의 원자적 저장, 동시 변경 충돌 응답.
