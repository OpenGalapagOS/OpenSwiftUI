# OpenSwiftUI

[English](../../README.md) · **한국어**

> Apple과 관계없는 독립 구현입니다. Apple Inc.와 제휴하거나 그 보증, 후원을 받지 않습니다.

## 무엇인가

[OpenSwiftUIProject/OpenSwiftUI](https://github.com/OpenSwiftUIProject/OpenSwiftUI)의 fork입니다.
[GalapagOS](https://github.com/OpenGalapagOS/GalapagOS)에서 쓰려고 OpenGalapagOS가 관리합니다. 담긴 것은
SwiftUI와 같은 API의 구현입니다.

이 문서는 fork에서 더한 것만 설명합니다. 짓는 법과 쓰는 법은 원본의 [README](../../README.md)에 있습니다.

## 브랜치

| 브랜치 | 담는 것 |
|---|---|
| `sync` | 원본의 `main` 그대로. 우리 커밋은 넣지 않습니다 |
| `develop` | 우리 작업. 원본의 변경은 `sync`에서 병합해 받습니다 |
| `main` | 공개하는 코드. `develop`에서 PR로 받습니다 |

## 라이선스

원본의 파일은 원본의 라이선스([MIT](../../LICENSE))를 그대로 따르고, 이 레포에서 고친 것도 같습니다. 새로
쓴 파일은 파일마다 라이선스를 적습니다. 원본의 파일 가운데 GPL-3.0이거나 Apple SDK의 헤더를 고친 것인 것은 빼 두었습니다. 목록은 [`excluded.txt`](../../.github/scripts/sync/excluded.txt)에 있습니다. 새로 쓸 예정이고, 그 전까지는 전체가 지어지지 않습니다.

## 상표

SwiftUI와 macOS는 미국과 그 밖의 나라에 등록된 Apple Inc.의 상표입니다.
