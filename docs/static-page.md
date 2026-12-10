# 정적 페이지 블록 편집기

운영자가 seesaw-console에서 블록을 조립해 소개 페이지 같은 정적 페이지를 만들고, 웹앱(seesaw-web-v2, review, fitness)이 게시본을 렌더링한다. 관련 이슈: KalGookSoo/seesaw#214(설계), 마일스톤 14·15·16.

## 결정 사항

| 항목 | 결정 | 근거·되돌리는 방법 |
| --- | --- | --- |
| 도메인 | 게시글(Article)을 재사용하지 않고 `tb_static_page` 새 도메인을 둔다 | 2026-12-10 결정 |
| 편집 권한 | 대상 사이트의 MANAGER·STAFF와 시스템 관리자(`SiteAuthorizationService.isOperatorOfSite`) | 2026-12-10 결정 |
| 저장 | 임시저장 `draft_json`, 게시 시 `published_json`과 서버가 정제한 `published_html` | 임시저장은 게시본에 영향 없음 |
| 스타일 | 인라인 style 대신 `ss-` 접두 class와 공통 CSS(`static-page.css`) | 저장소마다 같은 파일을 복사하고 버전 주석으로 맞춘다 |
| 스크립트 블록 | 동영상·슬라이드·지도는 HTML에 `data-block` 자리표시만 남기고 웹앱이 컴포넌트로 바꾼다 | 스크립트 없이도 링크·이미지가 보이게 만든다 |
| 공개 범위(#220) | **게시된 정적 페이지는 누구나 열람**한다. 연결 카테고리의 읽기 권한은 적용하지 않는다 | 가장 단순하고 되돌리기 쉬운 기본값. 권한을 적용하려면 공개 조회 API에서 `ContentReadGuard` 같은 판단을 추가하면 된다 |
| 기존 web-v2 STATIC_CONTENT 게시글(#235) | **자동 이전하지 않는다.** 카테고리에 정적 페이지를 연결하지 않았으면 기존처럼 게시글로 렌더링하고, 연결하면 정적 페이지로 렌더링한다 | 운영자가 콘솔에서 새로 작성해 연결하면 전환된다. 연결만 해제하면 원래 화면으로 돌아간다 |
| 게시 취소 | 상태만 DRAFT로 바꾸고 게시본은 남긴다(편집 초기화용). 공개 조회는 404 | |
| 이미지 저장 | 사이트를 참조하는 `INLINE_IMAGE` 첨부파일. HTML에는 `/api/attachments/{id}` 상대 경로로 넣는다 | 웹앱은 `/api` 프록시로 연다. 미사용 이미지 정리는 범위 밖 |

## 데이터

`tb_static_page` (DDL: `docs/sql/static-page.sql`, 운영 반영은 사용자가 직접 실행)

| 컬럼 | 설명 |
| --- | --- |
| site_id | 사이트 FK |
| slug | 사이트 내 고유 주소 이름. `^[a-z0-9]+(?:-[a-z0-9]+)*$`, 100자 |
| title | 제목 |
| status | `DRAFT` / `PUBLISHED` |
| draft_json | 편집 중인 tiptap JSON |
| published_json, published_html | 게시본 JSON, 정제한 HTML |
| published_at, published_by | 최근 게시일시·게시자 |
| meta_description, og_image_url | SEO |

`tb_category.static_page_id`: STATIC_CONTENT 카테고리가 표시할 정적 페이지(같은 사이트만, 다른 유형으로 바꾸면 해제, 페이지 삭제 시 `ON DELETE SET NULL`).

## API

백오피스(백오피스 토큰 + 사이트 운영진)

| 메서드 | 경로 | 설명 |
| --- | --- | --- |
| GET | `/api/backoffice/sites/{siteId}/static-pages` | 목록 `{ staticPages: [...] }` |
| POST | `/api/backoffice/sites/{siteId}/static-pages` | 생성 `{ slug, title, draftJson? }` (slug 중복 409) |
| GET | `/api/backoffice/sites/{siteId}/static-pages/{pageId}` | 상세(JSON 포함) |
| PUT | `/api/backoffice/sites/{siteId}/static-pages/{pageId}` | 제목·slug·SEO 수정 |
| PUT | `.../{pageId}/draft` | 임시저장 `{ draftJson }` |
| POST | `.../{pageId}/publish` | 게시 `{ json, html }` |
| POST | `.../{pageId}/unpublish` | 게시 취소 |
| DELETE | `.../{pageId}` | 삭제(연결 카테고리는 연결만 해제) |
| POST | `/api/backoffice/sites/{siteId}/media` | 이미지 업로드(multipart `files`, JPG·PNG·GIF·WEBP, 장당 10MB, 20장) → `{ media: [{ id, url, ... }] }` |

공개(인증 불필요)

| 메서드 | 경로 | 설명 |
| --- | --- | --- |
| GET | `/api/sites/{siteId}/static-pages/{slug}` | 게시본 `{ id, slug, title, html, metaDescription, ogImageUrl, publishedAt }` |
| GET | `/api/categories/{categoryId}/static-page` | 카테고리에 연결한 게시본 |

카테고리 응답(`CategoryResponse`)에 `staticPageId`가 추가되었고, 백오피스 카테고리 생성·수정 요청에 `staticPageId`를 받는다.

## 편집기 구조(seesaw-console)

- 왼쪽 구성요소 팔레트, 가운데 캔버스, 오른쪽 선택 블록 속성 패널의 3단 구성.
- 블록 = 문서 최상위 tiptap 커스텀 노드(그룹 `ssBlock`). 속성 패널은 노드 attrs를 편집한다. 되돌리기·복사·이동은 tiptap 트랜잭션이라 되돌릴 수 있다.
- 편집기 코드는 `src/staticPage/editor/`에 두고 콘솔 화면(목록·저장·게시)과 분리한다.
- 캔버스는 공통 CSS를 그대로 쓰고 폭(모바일 375px / PC)만 바꿔 미리본다. 반응형은 미디어 쿼리 대신 컨테이너 쿼리(`.ss-page`)로 처리해 미리보기 폭에도 반응한다.

## 블록 HTML 규격 (v1)

웹앱은 게시 HTML을 `<div class="ss-page">` 안에 넣는다. 모든 블록 최상위 요소는 `ss-block` class를 가진다.

| 블록 | 노드 | HTML |
| --- | --- | --- |
| 타이틀 텍스트 | `ssTitle` | `<section class="ss-block ss-title [ss-align-center]"><h2>…</h2></section>` |
| 본문형 텍스트 | `ssText` | `<section class="ss-block ss-text [ss-align-center]"><p>…</p></section>` |
| 목록형 텍스트 | `ssList` | `<section class="ss-block ss-list [ss-align-center]"><ul>(또는 <ol>)<li><p>…</p></li></ul></section>` |
| 이미지 한 장 | `ssImage` | `<figure class="ss-block ss-image [ss-align-center]" [data-viewer="true"]>[<a href>]<img src alt>[</a>]</figure>` |
| 이미지 여러 장 | `ssGallery` | `<section class="ss-block ss-gallery ss-gallery--{left\|right\|col1\|col2\|col3}" data-layout="…" [data-viewer="true"]><div class="ss-gallery-item"><figure class="ss-gallery-media"><img></figure><div class="ss-gallery-body"><h3 class="ss-gallery-title">…</h3><p class="ss-gallery-desc">…</p></div></div>…</section>` |
| 버튼 | `ssButton` | `<div class="ss-block ss-button ss-align-{left\|center\|right}"><a class="ss-btn ss-btn--{fill\|outline}" href>문구</a></div>` (URL은 http·https·tel·mailto) |
| 구분선 | `ssDivider` | `<div class="ss-block ss-divider ss-divider--{solid\|dashed} ss-space--{sm\|md\|lg}"><hr></div>` |
| 표 | `ssTable` | `<div class="ss-block ss-table"><table><tbody><tr><th><p>…</p></th>…</tr></tbody></table></div>` (셀 병합 없음) |
| 동영상(2단계) | `ssVideo` | `<div class="ss-block ss-video" data-block="video" data-provider="youtube" data-video-id="{11자 ID}"><a class="ss-video-link" href="https://www.youtube.com/watch?v=ID"><img src="https://i.ytimg.com/vi/ID/hqdefault.jpg" alt></a></div>` |
| 전환효과 이미지(3단계) | `ssSlide` | `<div class="ss-block ss-slide" data-block="slide" data-autoplay="true\|false" [data-viewer="true"]><div class="ss-slide-track"><figure class="ss-slide-item"><img></figure>…</div></div>` |
| 지도(3단계) | `ssMap` | `<div class="ss-block ss-map" data-block="map" data-lat data-lng data-name data-address><a class="ss-map-link" href="https://map.naver.com/…"><strong class="ss-map-name">…</strong><span class="ss-map-address">…</span></a></div>` |

스크립트가 없을 때: 동영상은 썸네일 링크, 슬라이드는 가로 스크롤(scroll-snap), 지도는 지도 서비스 링크로 보인다. 웹앱은 `data-block`을 찾아 임베드 플레이어, 자동 넘김 슬라이더, 지도 컴포넌트로 바꾸고 `data-viewer="true"` 이미지는 클릭 시 라이트박스로 연다.

## 정제 규칙(서버 `StaticPageHtmlSanitizer`, 웹앱 sanitize-html과 맞춘다)

- 허용 태그: `section div figure figcaption h2 h3 h4 p br strong b em i u s a span ul ol li img hr table thead tbody tr th td colgroup col`
- 허용 속성: 모든 태그 `class`(값은 `ss-` 접두만), `data-block`(video·slide·map), `data-layout`, `data-viewer`, `data-autoplay`(true·false), `data-video-id`(11자 ID), `data-provider`(youtube), `data-lat`, `data-lng`(숫자), `data-name`, `data-address`; `a[href title]`, `img[src alt width height loading]`, `ol[start]`, `th·td[colspan rowspan]`(숫자)
- 링크 프로토콜: http, https, mailto, tel, 사이트 상대 경로. 이미지: http, https, 사이트 상대 경로
- 제거: script, iframe, style 태그, `on*` 이벤트 속성, 인라인 style, 그 밖의 data-*
- 외부 링크에는 `rel="noopener noreferrer"`를 붙인다.

## 웹앱 렌더링

| 웹앱 | 경로 | 비고 |
|---|---|---|
| seesaw-web-v2 | `/articles?categoryType=STATIC_CONTENT&categoryId=…` | 카테고리에 정적 페이지를 연결했고 게시 상태면 게시본, 아니면 기존 게시글 화면. 본문을 sanitize-html로 한 번 더 정제 |
| review | `/pages/{slug}` | 사이트 도메인(`SITE_DOMAIN`)으로 사이트를 찾고 slug로 조회. 이미지는 `app/api/attachments/[id]` 프록시 |
| fitness | `/pages/{slug}` | review와 같음 |

- 공통 파일 `static-page.css`(ss-blocks v1)와 `enhance-static-page.ts`(동영상 재생, 크게 보기, 슬라이드, 지도)는 네 저장소에 같은 내용으로 복사해 둔다. 고칠 때 함께 맞춘다.
- 색은 각 웹앱이 `--ss-*` 변수를 테마에 맞게 덮어쓴다(web-v2 `ss-page--editorial`, fitness `ss-page--theme`, review `.static-page .ss-page`).
- 지도: 웹앱에 `NEXT_PUBLIC_NAVER_MAPS_CLIENT_ID`가 있으면 네이버 지도를 그리고, 없으면 지도 서비스 링크 카드만 보인다.
- 콘솔 지도 블록의 주소 검색은 `VITE_NAVER_MAPS_CLIENT_ID`(네이버 지도 JS geocoder, 콘솔 도메인을 NCP에 등록해야 함)가 있을 때만 켜지고, 없으면 위도·경도를 직접 입력한다.
