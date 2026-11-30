# syntax=docker/dockerfile:1

# ---- 빌드 단계: npm 과 개발 의존성은 이 단계에만 존재한다 ----
FROM node:24-alpine AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY index.html vite.config.js ./
COPY src ./src
# Vite 는 VITE_* 값을 빌드 시점에 번들에 넣는다. 공개되어도 되는 값만 넘길 것
ARG VITE_AUTH_URL=http://localhost:8081
ARG VITE_API_URL=http://localhost:8082
RUN npm run build

# ---- 실행 단계: 정적 파일만 비 root nginx 로 서빙 ----
FROM nginxinc/nginx-unprivileged:1.29-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/dist /usr/share/nginx/html
USER 101:101
EXPOSE 5173
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD ["wget", "-q", "-O", "/dev/null", "http://127.0.0.1:5173/"]
