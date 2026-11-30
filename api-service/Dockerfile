FROM golang:latest

WORKDIR /app
COPY . .
RUN go build -o api-service .

EXPOSE 8082
CMD ["./api-service"]
