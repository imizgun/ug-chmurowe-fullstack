REGISTRY   = localhost:5000
BACKEND    = $(REGISTRY)/product-backend
FRONTEND   = $(REGISTRY)/product-frontend
NETWORK    = product-net

.PHONY: all registry build tag push clean-images pull run stop clean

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
		-p 80:80 \
		$(FRONTEND):latest

stop:
	docker stop product-frontend product-backend 2>/dev/null || true
	docker rm product-frontend product-backend 2>/dev/null || true

clean: stop
	docker network rm $(NETWORK) 2>/dev/null || true
	docker stop registry 2>/dev/null || true
	docker rm registry 2>/dev/null || true
