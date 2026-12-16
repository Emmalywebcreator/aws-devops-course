"""Tracing (3.3): send one span per request to the ADOT collector sidecar, which forwards them to X-Ray.

Off unless OTEL_ENABLED=1, so local runs and tests need no collector.
"""
import os

from opentelemetry import trace
from opentelemetry.exporter.otlp.proto.grpc.trace_exporter import OTLPSpanExporter
from opentelemetry.instrumentation.fastapi import FastAPIInstrumentor
from opentelemetry.propagate import set_global_textmap
from opentelemetry.propagators.aws import AwsXRayPropagator
from opentelemetry.sdk.extension.aws.trace import AwsXRayIdGenerator
from opentelemetry.sdk.resources import Resource
from opentelemetry.sdk.trace import TracerProvider
from opentelemetry.sdk.trace.export import BatchSpanProcessor


def setup_tracing(app):
    if os.getenv("OTEL_ENABLED") != "1":
        return  # off by default: local runs and tests need no collector
    provider = TracerProvider(
        resource=Resource.create({"service.name": "orders-api", "deployment.environment": os.getenv("ENV", "dev")}),
        id_generator=AwsXRayIdGenerator(),
    )
    provider.add_span_processor(BatchSpanProcessor(OTLPSpanExporter(endpoint="http://localhost:4317", insecure=True)))
    trace.set_tracer_provider(provider)
    set_global_textmap(AwsXRayPropagator())
    FastAPIInstrumentor.instrument_app(app)
