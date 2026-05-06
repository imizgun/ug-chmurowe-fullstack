REGISTRY        = localhost:5000
BACKEND         = $(REGISTRY)/product-backend
FRONTEND        = $(REGISTRY)/product-frontend
NGINX_PROXY     = $(REGISTRY)/nginx-proxy
WORKER_IMG      = $(REGISTRY)/product-worker
NETWORK         = product-net
BUILDX_BUILDER  = multiarch
BUILD_DATE      = $(shell date -u +%Y-%m-%dT%H:%M:%SZ)

# --- v5: network segments ---
PROXY_NET       = proxy-net
APP_NET         = app-net
DB_NET          = db-net

# Static IP assignments
NGINX_IP        = 172.30.0.2
B1_PROXY_IP     = 172.30.0.10
B2_PROXY_IP     = 172.30.0.11
WORKER_APP_IP   = 172.31.0.10
REDIS_IP        = 172.31.0.20
POSTGRES_IP     = 172.32.0.20
B1_DB_IP        = 172.32.0.10
B2_DB_IP        = 172.32.0.11
WORKER_DB_IP    = 172.32.0.30

# Custom MAC addresses (locally-administered, unicast: 02:xx:xx:xx:xx:xx)
NGINX_MAC       = 02:42:ac:1e:00:02
B1_MAC          = 02:42:ac:1e:00:0a
B2_MAC          = 02:42:ac:1e:00:0b
WORKER_MAC      = 02:42:ac:1f:00:0a
REDIS_MAC       = 02:42:ac:1f:00:14
POSTGRES_MAC    = 02:42:ac:20:00:14

.PHONY: all registry build tag push clean-images pull run stop clean \
        build-v2 tag-v2 push-v2 clean-images-v2 pull-v2 run-v2 stop-v2 all-v2 \
        all-v3 buildx-setup buildx-build buildx-inspect run-v3 stop-v3 \
        all-v4 buildx-build-v4 buildx-inspect-v4 inspect-labels run-v4 stop-v4 \
        context-size-demo \
        all-v5 buildx-build-v5 buildx-inspect-v5 volumes-v5 run-v5 stop-v5 clean-v5 \
        run-dev-v5 stop-dev-v5 backup-v5 restore-v5 inspect-volumes-v5 \
        all-v6 build-v6 push-v6 networks-v6 run-v6 stop-v6 clean-v6 \
        inspect-v6 dns-demo-v6 host-demo-v6 none-demo-v6 lb-demo-v6

# --- v1 ---

all: registry build tag push clean-images pull run

registry:
	docker run -d -p 5000:5000 --name registry --restart=always registry:2 2>/dev/null || true

build:
	docker build -t product-backend:v1 ./backend
	docker build -t product-frontend:v1 ./frontend

tag:
	docker tag product-backend:v1 $(BACKEND):v1
	docker tag product-backend:v1 $(BACKEND):latest
	docker tag product-frontend:v1 $(FRONTEND):v1
	docker tag product-frontend:v1 $(FRONTEND):latest

push:
	docker push $(BACKEND):v1
	docker push $(BACKEND):latest
	docker push $(FRONTEND):v1
	docker push $(FRONTEND):latest

clean-images:
	docker rmi product-backend:v1 product-frontend:v1 \
		$(BACKEND):v1 $(BACKEND):latest \
		$(FRONTEND):v1 $(FRONTEND):latest

pull:
	docker pull $(BACKEND):latest
	docker pull $(FRONTEND):latest

run:
	docker network create $(NETWORK) 2>/dev/null || true
	docker run -d --name product-backend \
		--network $(NETWORK) \
		--network-alias backend \
		$(BACKEND):latest
	docker run -d --name product-frontend \
		--network $(NETWORK) \
		-p 80:8080 \
		$(FRONTEND):latest

stop:
	docker stop product-frontend product-backend 2>/dev/null || true
	docker rm product-frontend product-backend 2>/dev/null || true

clean: stop
	docker network rm $(NETWORK) 2>/dev/null || true
	docker stop registry 2>/dev/null || true
	docker rm registry 2>/dev/null || true

# --- v2: load balancing ---

all-v2: registry build-v2 tag-v2 push-v2 clean-images-v2 pull-v2 run-v2

build-v2:
	docker build -t product-frontend:v2 ./frontend

tag-v2:
	docker tag product-frontend:v2 $(FRONTEND):v2
	docker tag product-frontend:v2 $(FRONTEND):latest

push-v2:
	docker push $(FRONTEND):v2
	docker push $(FRONTEND):latest

clean-images-v2:
	docker rmi product-frontend:v2 \
		$(FRONTEND):v2 $(FRONTEND):latest

pull-v2:
	docker pull $(BACKEND):latest
	docker pull $(FRONTEND):v2

run-v2:
	docker network create $(NETWORK) 2>/dev/null || true
	docker run -d --name api-a \
		--network $(NETWORK) \
		--network-alias api-a \
		-e INSTANCE_ID=api-a \
		$(BACKEND):latest
	docker run -d --name api-b \
		--network $(NETWORK) \
		--network-alias api-b \
		-e INSTANCE_ID=api-b \
		$(BACKEND):latest
	docker run -d --name product-frontend \
		--network $(NETWORK) \
		-p 80:8080 \
		$(FRONTEND):v2

stop-v2:
	docker stop product-frontend api-a api-b 2>/dev/null || true
	docker rm product-frontend api-a api-b 2>/dev/null || true

# --- v3: multi-platform buildx ---

all-v3: registry buildx-setup buildx-build buildx-inspect

buildx-setup:
	docker buildx create --name $(BUILDX_BUILDER) \
		--driver docker-container \
		--driver-opt network=host \
		--config buildkitd.toml \
		--use 2>/dev/null || docker buildx use $(BUILDX_BUILDER)
	docker buildx inspect --bootstrap

buildx-build:
	docker buildx build \
		--platform linux/amd64,linux/arm64 \
		--tag $(BACKEND):v3 \
		--tag $(BACKEND):latest \
		--push \
		./backend
		
	docker buildx build \
		--platform linux/amd64,linux/arm64 \
		--tag $(FRONTEND):v3 \
		--tag $(FRONTEND):latest \
		--push \
		./frontend

buildx-inspect:
	docker buildx imagetools inspect $(BACKEND):v3
	docker buildx imagetools inspect $(FRONTEND):v3

run-v3:
	docker network create $(NETWORK) 2>/dev/null || true
	docker run -d --name product-backend \
		--network $(NETWORK) \
		--network-alias backend \
		--network-alias api-a \
		--network-alias api-b \
		$(BACKEND):v3
		
	docker run -d --name product-frontend \
		--network $(NETWORK) \
		-p 80:8080 \
		$(FRONTEND):v3

stop-v3:
	docker stop product-frontend product-backend 2>/dev/null || true
	docker rm product-frontend product-backend 2>/dev/null || true

# --- v4: tests + OCI labels + .dockerignore ---

all-v4: registry buildx-setup buildx-build-v4 buildx-inspect-v4

buildx-build-v4:
	docker buildx build \
		--platform linux/amd64,linux/arm64 \
		--build-arg BUILD_DATE=$(BUILD_DATE) \
		--build-arg VERSION=v4 \
		--build-arg NODE_ENV=production \
		--tag $(BACKEND):v4 \
		--tag $(BACKEND):latest \
		--push \
		./backend
		
	docker buildx build \
		--platform linux/amd64,linux/arm64 \
		--build-arg BUILD_DATE=$(BUILD_DATE) \
		--build-arg VERSION=v4 \
		--build-arg NODE_ENV=production \
		--tag $(FRONTEND):v4 \
		--tag $(FRONTEND):latest \
		--push \
		./frontend

buildx-inspect-v4:
	docker buildx imagetools inspect $(BACKEND):v4
	docker buildx imagetools inspect $(FRONTEND):v4

inspect-labels:
	docker build \
		--build-arg BUILD_DATE=$(BUILD_DATE) \
		--build-arg VERSION=v4 \
		--build-arg NODE_ENV=production \
		--tag product-backend:v4-local \
		./backend
		
	docker build \
		--build-arg BUILD_DATE=$(BUILD_DATE) \
		--build-arg VERSION=v4 \
		--build-arg NODE_ENV=production \
		--tag product-frontend:v4-local \
		./frontend
	@echo "\n--- Backend labels ---"
	docker inspect product-backend:v4-local --format='{{json .Config.Labels}}' | python3 -m json.tool
	
	@echo "\n--- Frontend labels ---"
	docker inspect product-frontend:v4-local --format='{{json .Config.Labels}}' | python3 -m json.tool

context-size-demo:
	@echo "=== WITH .dockerignore ==="
	docker build --no-cache -t context-test-with ./backend 2>&1 | grep "load build context\|transferring"
	
	@echo "\n=== WITHOUT .dockerignore (rename to disable) ==="
	mv ./backend/.dockerignore ./backend/.dockerignore.bak
	
	docker build --no-cache -t context-test-without ./backend 2>&1 | grep "load build context\|transferring"
	mv ./backend/.dockerignore.bak ./backend/.dockerignore
	docker rmi context-test-with context-test-without 2>/dev/null || true

run-v4:
	docker network create $(NETWORK) 2>/dev/null || true
	
	docker run -d --name product-backend \
		--network $(NETWORK) \
		--network-alias backend \
		--network-alias api-a \
		--network-alias api-b \
		$(BACKEND):v4
		
	docker run -d --name product-frontend \
		--network $(NETWORK) \
		-p 80:8080 \
		$(FRONTEND):v4

stop-v4:
	docker stop product-frontend product-backend 2>/dev/null || true
	docker rm product-frontend product-backend 2>/dev/null || true

# ─────────────────────────────────────────────────────────────────────────────
# v5: PostgreSQL + Redis + volumes (named, tmpfs, bind mount)
# ─────────────────────────────────────────────────────────────────────────────
#
# Volume strategy:
#   named volume  pg-data       — PostgreSQL data, survives container lifecycle
#   named volume  backend-logs  — access logs, survive backend restarts
#   tmpfs /data                 — Redis: ephemeral cache, zero disk writes
#   tmpfs /tmp                  — backend: temp processing, never persisted
#   bind mount nginx.conf       — frontend: editable without rebuild
#   tmpfs /tmp                  — frontend nginx: proxy_temp, client_body_temp

PG_VOLUME    = pg-data
BACKEND_LOGS = backend-logs

all-v5: registry buildx-setup buildx-build-v5 buildx-inspect-v5

buildx-build-v5:
	docker buildx build \
		--platform linux/amd64,linux/arm64 \
		--build-arg BUILD_DATE=$(BUILD_DATE) \
		--build-arg VERSION=v5 \
		--tag $(BACKEND):v5 \
		--tag $(BACKEND):latest \
		--push \
		./backend
		
	docker buildx build \
		--platform linux/amd64,linux/arm64 \
		--build-arg BUILD_DATE=$(BUILD_DATE) \
		--build-arg VERSION=v5 \
		--tag $(FRONTEND):v5 \
		--tag $(FRONTEND):latest \
		--push \
		./frontend

buildx-inspect-v5:
	docker buildx imagetools inspect $(BACKEND):v5
	docker buildx imagetools inspect $(FRONTEND):v5

volumes-v5:
	docker volume create $(PG_VOLUME)    2>/dev/null || true
	docker volume create $(BACKEND_LOGS) 2>/dev/null || true

run-v5: volumes-v5
	docker network create $(NETWORK) 2>/dev/null || true
	
	docker run -d --name postgres \
		--network $(NETWORK) \
		-e POSTGRES_USER=product \
		-e POSTGRES_PASSWORD=product123 \
		-e POSTGRES_DB=products \
		-v $(PG_VOLUME):/var/lib/postgresql/data \
		postgres:15-alpine
		
	docker run -d --name redis \
		--network $(NETWORK) \
		--tmpfs /data:size=64m \
		redis:7-alpine redis-server --save ""
		
	docker run -d --name product-backend \
		--network $(NETWORK) \
		-e DATABASE_URL=postgresql://product:product123@postgres:5432/products \
		-e REDIS_URL=redis://redis:6379 \
		-e PORT=3000 \
		-v $(BACKEND_LOGS):/app/logs \
		--tmpfs /tmp:size=64m \
		$(BACKEND):v5
		
	docker run -d --name product-frontend \
		--network $(NETWORK) \
		-p 80:8080 \
		-v "$(CURDIR)/frontend/nginx.conf:/etc/nginx/nginx.conf:ro" \
		--tmpfs /tmp:size=64m \
		$(FRONTEND):v5

stop-v5:
	docker stop product-frontend product-backend redis postgres 2>/dev/null || true
	docker rm   product-frontend product-backend redis postgres 2>/dev/null || true

clean-v5: stop-v5
	docker volume rm $(PG_VOLUME) $(BACKEND_LOGS) 2>/dev/null || true
	docker network rm $(NETWORK) 2>/dev/null || true

# Backend w trybie deweloperskim: bind mount kodu + nodemon (bez docker build)
run-dev-v5:
	bash run_dev.sh

stop-dev-v5:
	docker stop product-backend-dev 2>/dev/null || true
	docker rm   product-backend-dev 2>/dev/null || true

# Backup named volume pg-data z sygnaturą czasową
backup-v5:
	bash backup.sh

# Przywróć z archiwum: make restore-v5 BACKUP=backup_pg_20240101_120000.tar.gz
restore-v5:
	bash restore.sh $(BACKUP)

# Wyświetl lokalizację, rozmiar i kontenery dla każdego named volume
inspect-volumes-v5:
	bash inspect_volumes.sh

# ─────────────────────────────────────────────────────────────────────────────
# v6: three isolated network segments + nginx reverse-proxy + worker
# ─────────────────────────────────────────────────────────────────────────────
#
# Topology:
#   proxy-net (172.20.0.0/24): nginx-proxy, backend_1, backend_2
#   app-net   (172.21.0.0/24): worker, redis
#   db-net    (172.22.0.0/24): postgres, backend_1, backend_2, worker
#
# All containers use static --ip and custom --mac-address.

all-v6: registry build-v6 push-v6 networks-v6 run-v6

build-v6:
	docker build \
		--build-arg BUILD_DATE=$(BUILD_DATE) \
		--build-arg VERSION=v6 \
		-t product-backend:v6 ./backend
	docker build -t nginx-proxy:v6  ./nginx-proxy
	docker build -t product-worker:v6 ./worker

push-v6:
	docker tag product-backend:v6 $(BACKEND):v6
	docker tag nginx-proxy:v6     $(NGINX_PROXY):v6
	docker tag product-worker:v6  $(WORKER_IMG):v6
	docker push $(BACKEND):v6
	docker push $(NGINX_PROXY):v6
	docker push $(WORKER_IMG):v6

networks-v6:
	docker network rm $(PROXY_NET) $(APP_NET) $(DB_NET) 2>/dev/null || true
	docker network create \
		--driver bridge --subnet 172.30.0.0/24 --gateway 172.30.0.1 \
		$(PROXY_NET)
	docker network create \
		--driver bridge --subnet 172.31.0.0/24 --gateway 172.31.0.1 \
		$(APP_NET)
	docker network create \
		--driver bridge --subnet 172.32.0.0/24 --gateway 172.32.0.1 \
		$(DB_NET)

run-v6: stop-v6 networks-v6
	docker run -d --name postgres \
		--network $(DB_NET) --ip $(POSTGRES_IP) --mac-address $(POSTGRES_MAC) \
		-e POSTGRES_USER=worker -e POSTGRES_PASSWORD=worker123 -e POSTGRES_DB=tasks \
		postgres:15-alpine
		
	docker run -d --name redis \
		--network $(APP_NET) --ip $(REDIS_IP) --mac-address $(REDIS_MAC) \
		redis:7-alpine
		
	docker run -d --name backend_1 \
		--network $(PROXY_NET) --ip $(B1_PROXY_IP) --mac-address $(B1_MAC) \
		-e PORT=3000 -e INSTANCE_ID=backend_1 \
		$(BACKEND):v6
		
	docker network connect --ip $(B1_DB_IP) $(DB_NET) backend_1
	
	docker run -d --name backend_2 \
		--network $(PROXY_NET) --ip $(B2_PROXY_IP) --mac-address $(B2_MAC) \
		-e PORT=3001 -e INSTANCE_ID=backend_2 \
		$(BACKEND):v6
		
	docker network connect --ip $(B2_DB_IP) $(DB_NET) backend_2
	
	docker run -d --name worker \
		--network $(APP_NET) --ip $(WORKER_APP_IP) --mac-address $(WORKER_MAC) \
		-e REDIS_URL=redis://redis:6379 \
		-e DATABASE_URL=postgresql://worker:worker123@postgres:5432/tasks \
		$(WORKER_IMG):v6
		
	docker network connect --ip $(WORKER_DB_IP) $(DB_NET) worker
	
	docker run -d --name nginx-proxy \
		--network $(PROXY_NET) --ip $(NGINX_IP) --mac-address $(NGINX_MAC) \
		-p 80:80 \
		$(NGINX_PROXY):v6

stop-v6:
	docker stop nginx-proxy backend_1 backend_2 worker redis postgres 2>/dev/null || true
	docker rm ginx-proxy backend_1 backend_2 worker redis postgres 2>/dev/null || true

clean-v6: stop-v6
	docker network rm $(PROXY_NET) $(APP_NET) $(DB_NET) 2>/dev/null || true

inspect-v6:
	@for c in nginx-proxy backend_1 backend_2 worker redis postgres; do \
		echo ""; \
		echo "=== $$c ==="; \
		docker inspect $$c \
			--format '{{range $$net, $$cfg := .NetworkSettings.Networks}}  {{$$net}}: IP={{$$cfg.IPAddress}}  MAC={{$$cfg.MacAddress}}{{"\n"}}{{end}}'; \
	done

dns-demo-v6:
	-docker rm -f dns_a dns_b 2>/dev/null; true
	docker run -d --name dns_a alpine sleep 60
	docker run -d --name dns_b alpine sleep 60
	@echo "--- ping po nazwie (oczekiwany błąd — default bridge) ---"
	-docker exec dns_a ping -c2 dns_b 2>&1 || \
		echo ">>> Brak DNS w sieci domyślnej"
	@B_IP=$$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' dns_b); \
		echo "IP dns_b = $$B_IP"; \
		docker exec dns_a ping -c2 $$B_IP
	docker stop dns_a dns_b; docker rm dns_a dns_b
	docker network create dns-test-net 2>/dev/null || true
	docker run -d --name dns_c --network dns-test-net alpine sleep 60
	docker run -d --name dns_d --network dns-test-net alpine sleep 60
	@echo "--- ping po nazwie (user-defined bridge — DNS działa) ---"
	docker exec dns_c ping -c2 dns_d
	docker stop dns_c dns_d; docker rm dns_c dns_d
	docker network rm dns-test-net

host-demo-v6:
	@echo "=== --network host: kontener współdzieli stos sieciowy hosta ==="
	@echo "--- interfejsy hosta ---"
	ip addr show | grep -E "^[0-9]+:|inet "
	@echo "--- te same interfejsy widoczne wewnątrz kontenera ---"
	docker run --rm --network host alpine ip addr show | grep -E "^[0-9]+:|inet "
	@echo "--- porty nasłuchujące na hoście widoczne z kontenera (ss -tlnp) ---"
	docker run --rm --network host alpine sh -c "apk add -q iproute2 ss 2>/dev/null || true; ss -tlnp 2>/dev/null || netstat -tlnp 2>/dev/null || echo 'brak narzędzia ss/netstat w obrazie'"

none-demo-v6:
	@echo "=== --network none: kontener całkowicie odizolowany od sieci ==="
	docker run --rm --network none alpine ip addr show | grep -E "^[0-9]+:|inet "