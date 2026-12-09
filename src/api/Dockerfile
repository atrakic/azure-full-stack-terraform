FROM golang:1.26-alpine AS builder
WORKDIR /src

COPY <<hello.txt .
Hello, World!
hello.txt

RUN <<EOF cat > main.go
package main

import (
    "context"
    "encoding/json"
    "errors"
    "fmt"
    "log"
    "net/http"
    "os"
    "os/signal"
    "runtime"
    "syscall"
    "time"

    "go.opentelemetry.io/contrib/instrumentation/net/http/otelhttp"
    "go.opentelemetry.io/otel"
    otlpmetric "go.opentelemetry.io/otel/exporters/otlp/otlpmetric/otlpmetrichttp"
    otlptrace "go.opentelemetry.io/otel/exporters/otlp/otlptrace/otlptracehttp"
    "go.opentelemetry.io/otel/attribute"
    "go.opentelemetry.io/otel/propagation"
    sdkmetric "go.opentelemetry.io/otel/sdk/metric"
    "go.opentelemetry.io/otel/sdk/resource"
    sdktrace "go.opentelemetry.io/otel/sdk/trace"

    httpSwagger "github.com/swaggo/http-swagger"
)

// @title System Info API
// @version 1.0
// @description A simple API to get system information
// @BasePath /api
type SystemInfo struct {
    Hostname        string    \`json:"hostname"\`
    GoVersion       string    \`json:"go_version"\`
    OS              string    \`json:"os"\`
    Arch            string    \`json:"arch"\`
    CPUCores        int       \`json:"cpu_cores"\`
    MemoryAllocated float64   \`json:"memory_mb"\`
    Timestamp       time.Time \`json:"timestamp"\`
}

func getSystemInfo() SystemInfo {
    hostname, _ := os.Hostname()

    var m runtime.MemStats
    runtime.ReadMemStats(&m)

    return SystemInfo{
        Hostname:        hostname,
        GoVersion:       runtime.Version(),
        OS:              runtime.GOOS,
        Arch:            runtime.GOARCH,
        CPUCores:        runtime.NumCPU(),
        MemoryAllocated: float64(m.Alloc) / 1024 / 1024,
        Timestamp:       time.Now(),
    }
}

// @Summary Get system information
// @Description Get detailed system information including hostname, Go version, OS, architecture, CPU cores, and memory usage
// @Tags system
// @Accept json
// @Produce json
// @Success 200 {object} SystemInfo
// @Router /v1 [get]
func systemInfoHandler(w http.ResponseWriter, r *http.Request) {
    sysInfo := getSystemInfo()

    w.Header().Set("Content-Type", "application/json")
    w.WriteHeader(http.StatusOK)
    json.NewEncoder(w).Encode(sysInfo)
}

func initializeTelemetry(ctx context.Context) (func(context.Context) error, error) {
    if os.Getenv("OTEL_EXPORTER_OTLP_ENDPOINT") == "" {
        log.Println("OpenTelemetry export disabled: OTEL_EXPORTER_OTLP_ENDPOINT is unset")
        return func(context.Context) error { return nil }, nil
    }

    traceExporter, err := otlptrace.New(ctx)
    if err != nil {
        return nil, fmt.Errorf("create OTLP trace exporter: %w", err)
    }
    metricExporter, err := otlpmetric.New(ctx)
    if err != nil {
        return nil, fmt.Errorf("create OTLP metric exporter: %w", err)
    }
    telemetryResource, err := resource.New(ctx, resource.WithAttributes(
        attribute.String("service.name", "api"),
    ))
    if err != nil {
        return nil, fmt.Errorf("create telemetry resource: %w", err)
    }

    tracerProvider := sdktrace.NewTracerProvider(
        sdktrace.WithBatcher(traceExporter),
        sdktrace.WithResource(telemetryResource),
    )
    meterProvider := sdkmetric.NewMeterProvider(
        sdkmetric.WithReader(sdkmetric.NewPeriodicReader(metricExporter)),
        sdkmetric.WithResource(telemetryResource),
    )
    otel.SetTracerProvider(tracerProvider)
    otel.SetMeterProvider(meterProvider)
    otel.SetTextMapPropagator(propagation.NewCompositeTextMapPropagator(
        propagation.TraceContext{},
        propagation.Baggage{},
    ))

    return func(shutdownCtx context.Context) error {
        return errors.Join(
            meterProvider.Shutdown(shutdownCtx),
            tracerProvider.Shutdown(shutdownCtx),
        )
    }, nil
}

func main() {
    shutdownTelemetry, err := initializeTelemetry(context.Background())
    if err != nil {
        log.Fatalf("initialize OpenTelemetry: %v", err)
    }

    mux := http.NewServeMux()
    mux.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
        w.Header().Set("Content-Type", "text/plain")
        http.ServeFile(w, r, "hello.txt")
    })

    // @Summary Health check
    // @Tags system
    // @Produce plain
    // @Success 200 {string} string "OK"
    // @Router /health [get]
    mux.HandleFunc("/health", func(w http.ResponseWriter, r *http.Request) {
        w.Header().Set("Content-Type", "text/plain")
        w.WriteHeader(http.StatusOK)
        w.Write([]byte("OK"))
    })

    mux.HandleFunc("/v1", systemInfoHandler)

    // Serve static files from docs directory
    mux.Handle("/docs/", http.StripPrefix("/docs/", http.FileServer(http.Dir("./docs"))))

    // Serve Swagger UI at /swagger/
    mux.Handle("/swagger/", httpSwagger.Handler(
        httpSwagger.URL("/docs/swagger.json"),
        httpSwagger.DeepLinking(true),
    ))

    port := os.Getenv("PORT")
    if port == "" {
        port = "3000"
    }
    addr := ":" + port
    srv := &http.Server{
        Addr:              addr,
        Handler:           otelhttp.NewHandler(mux, "api"),
        ReadHeaderTimeout: 5 * time.Second,
        IdleTimeout:       60 * time.Second,
    }

    go func() {
        log.Printf("System Info Server starting on %s", addr)
        log.Printf("Swagger documentation available at: http://localhost%s/swagger/", addr)
        if err := srv.ListenAndServe(); err != nil && err != http.ErrServerClosed {
            log.Fatalf("listen: %s\n", err)
        }
    }()

    quit := make(chan os.Signal, 1)
    signal.Notify(quit, syscall.SIGINT, syscall.SIGTERM)
    <-quit
    log.Println("Shutting down server...")
    ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
    defer cancel()
    if err := srv.Shutdown(ctx); err != nil {
        log.Fatalf("Server forced to shutdown: %v", err)
    }
    telemetryCtx, stopTelemetry := context.WithTimeout(context.Background(), 10*time.Second)
    defer stopTelemetry()
    if err := shutdownTelemetry(telemetryCtx); err != nil {
        log.Printf("flush OpenTelemetry: %v", err)
    }
    log.Println("Server exited")
}
EOF

# Initialize Go module and download dependencies
RUN go mod init atrakic/api \
    && go get go.opentelemetry.io/contrib/instrumentation/net/http/otelhttp@v0.73.0 \
        go.opentelemetry.io/otel/exporters/otlp/otlpmetric/otlpmetrichttp@v1.48.0 \
        go.opentelemetry.io/otel/exporters/otlp/otlptrace/otlptracehttp@v1.48.0 \
        go.opentelemetry.io/otel/sdk@v1.48.0 \
    && go mod tidy

# Install swaggo CLI to generate swagger docs
RUN go install github.com/swaggo/swag/cmd/swag@latest

# Generate swagger documentation
RUN swag init --parseDependency \
    --parseInternal --generalInfo main.go --output docs

RUN CGO_ENABLED=0 GOOS=linux go build \
    -a -installsuffix cgo \
    -o sysinfo main.go

FROM scratch AS final
LABEL org.opencontainers.image.source="https://github.com/atrakic/azure-full-stack-terraform"
WORKDIR /app
COPY --from=builder /etc/passwd /etc/passwd
COPY --from=builder /src/sysinfo .
COPY --from=builder /src/hello.txt .
COPY --from=builder /src/docs ./docs
USER nobody
ENV PORT=3000 \
    OTEL_EXPORTER_OTLP_METRICS_TEMPORALITY_PREFERENCE=delta
EXPOSE 3000
ENTRYPOINT ["./sysinfo"]
