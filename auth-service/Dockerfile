# syntax=docker/dockerfile:1

# ---- 빌드 단계: 컴파일러와 소스는 이 단계에만 존재한다 ----
FROM golang:1.27-alpine AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY *.go ./
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /out/auth-service .

# ---- 실행 단계: 바이너리만 담은 최소 이미지, 비 root 사용자로 실행 ----
FROM alpine:3.23
RUN addgroup -S -g 10001 app && adduser -S -D -H -u 10001 -G app app
COPY --from=build /out/auth-service /usr/local/bin/auth-service
USER 10001:10001

# JWT_SECRET 등 시크릿은 이미지에 넣지 않고 실행 시 환경변수로 주입한다
ENV PORT=8081
EXPOSE 8081
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD ["wget", "-q", "-O", "/dev/null", "http://127.0.0.1:8081/health"]
ENTRYPOINT ["/usr/local/bin/auth-service"]
