FROM golang:1.24-alpine AS build
WORKDIR /src
COPY go.mod main.go ./
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /amethyst-server .

FROM alpine:3.22
RUN addgroup -S amethyst && adduser -S -G amethyst amethyst && mkdir -p /data && chown amethyst:amethyst /data
COPY --from=build /amethyst-server /usr/local/bin/amethyst-server
USER amethyst
ENV AMETHYST_LISTEN=0.0.0.0:8080 AMETHYST_DATA=/data/state.json
EXPOSE 8080
ENTRYPOINT ["amethyst-server"]
