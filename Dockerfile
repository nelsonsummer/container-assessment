# ============================================
# STAGE 1: Build the Go binary
# ============================================
FROM golang:1.24-alpine AS builder

RUN apk add --no-cache git ca-certificates

WORKDIR /app

# Copy dependency files into their correct subdirectory path
COPY MuchToDo/go.mod MuchToDo/go.sum ./MuchToDo/

# Step into the module directory to download dependencies
WORKDIR /app/MuchToDo
RUN go mod download

# Copy the remaining source code into the subdirectory
COPY MuchToDo/ .

# Build the binary using explicit BuildKit cache mounts
RUN --mount=type=cache,target=/go/pkg/mod \
    --mount=type=cache,target=/root/.cache/go-build \
    CGO_ENABLED=0 GOOS=linux go build -v -ldflags="-w -s" -o /app/much-to-do ./cmd/api/main.go

# ============================================
# STAGE 2: Create the runtime image with shell
# ============================================
FROM alpine:3.21

WORKDIR /app

# Copy the compiled binary directly from the builder root
COPY --from=builder /app/much-to-do .

# Corrected path: Check the builder's source directory for docs
COPY --from=builder /app/MuchToDo/docs* ./docs/

RUN adduser -D -u 65532 appuser && chown -R appuser:appuser /app
USER appuser

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD wget -qO- http://localhost:8080/health || exit 1

ENTRYPOINT ["/app/much-to-do"]
