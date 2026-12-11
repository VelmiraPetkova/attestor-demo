# Build from the repository root so the demo data can be baked in:
#   docker build -f mcp-server/Dockerfile -t mcp-server:dev .
FROM python:3.12-slim

WORKDIR /app

COPY mcp-server/requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY mcp-server/server.py mcp-server/smoke_test.py ./

# The synthetic demo data is tiny, so it ships inside the image. This keeps the
# demo independent of hostPath mounts on the kind node.
COPY model/data/ /data/
COPY model/mapping.yaml /config/mapping.yaml
ENV MAPPING_FILE=/config/mapping.yaml

EXPOSE 8080
CMD ["python", "server.py"]
