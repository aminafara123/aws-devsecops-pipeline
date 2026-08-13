"""Hello handler for the aws-devsecops-pipeline demo service.

This function is deliberately tiny: the point of the project is the pipeline
that delivers it (OIDC auth, security scanning, Terraform), not the workload.
It answers Lambda Function URL requests with a JSON document containing the
deployed version and the current UTC timestamp, which makes it easy to confirm
that a pipeline run actually shipped a new build.
"""

import json
import os
from datetime import datetime, timezone
from typing import Any


def lambda_handler(event: dict[str, Any], context: Any) -> dict[str, Any]:
    """Handle a Lambda Function URL (or direct invoke) request.

    Args:
        event: The Function URL request payload. Unused - the endpoint takes
            no input by design.
        context: The Lambda context object (None when run locally).

    Returns:
        A Function URL response dict with a JSON body reporting the service
        version (from the APP_VERSION environment variable set by Terraform),
        the current UTC timestamp, and the request ID.
    """
    body = {
        "service": "aws-devsecops-pipeline demo",
        "message": "Hello from a pipeline with zero long-lived AWS keys.",
        "version": os.environ.get("APP_VERSION", "0.0.0-local"),
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "request_id": getattr(context, "aws_request_id", "local"),
    }
    return {
        "statusCode": 200,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(body),
    }


if __name__ == "__main__":
    # Local smoke test: python3 infra/src/handler.py
    response = lambda_handler({}, None)
    print(json.dumps(json.loads(response["body"]), indent=2))
