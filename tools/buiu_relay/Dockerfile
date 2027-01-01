FROM golang:1.24-alpine AS builder
WORKDIR /app
COPY . .
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /buiu_relay .

FROM gcr.io/distroless/static-debian12:nonroot
COPY --from=builder /buiu_relay /buiu_relay
ENV PORT=8080
EXPOSE 8080
ENTRYPOINT ["/buiu_relay"]
