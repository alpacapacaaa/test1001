FROM golang:latest

WORKDIR /app
COPY . .
RUN go build -o auth-service .

EXPOSE 8081
CMD ["./auth-service"]
