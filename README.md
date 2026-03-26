# Product Dashboard

Aplikacja webowa składająca się z frontendu React oraz backendu Node.js/Express, uruchomiona w kontenerach Docker z Nginx jako serwerem i reverse proxy.

## Szybki start

```bash
make        # uruchamia całe środowisko od zera
make stop   # zatrzymuje i usuwa kontenery
make clean  # stop + usuwa sieć i rejestr
```

Poszczególne kroki można też uruchamiać osobno:

```bash
make registry      # uruchom lokalny rejestr obrazów
make build         # zbuduj obrazy
make tag           # otaguj obrazy
make push          # wypchnij do rejestru
make clean-images  # usuń lokalne kopie obrazów
make pull          # pobierz obrazy z rejestru
make run           # uruchom kontenery
```

## Struktura projektu

```
fullstack-app/
├── backend/
│   ├── index.js
│   ├── package.json
│   └── Dockerfile
├── frontend/
│   ├── public/
│   │   └── index.html
│   ├── src/
│   │   ├── index.js
│   │   ├── App.js
│   │   └── pages/
│   │       ├── Home.js
│   │       ├── Products.js
│   │       └── Stats.js
│   ├── package.json
│   ├── nginx.conf
│   └── Dockerfile
├── Makefile
└── README.md
```

## Widoki aplikacji

| Ścieżka | Opis |
|---|---|
| `/` | Strona główna |
| `/products` | Lista produktów z formularzem dodawania |
| `/stats` | Statystyki: liczba produktów i ID instancji backendu |

## Endpointy API

| Metoda | Endpoint | Opis |
|---|---|---|
| GET | `/api/items` | Zwraca listę wszystkich produktów |
| POST | `/api/items` | Dodaje nowy produkt `{ name, price }` |
| GET | `/api/stats` | Zwraca `{ total, instance }`, cache 30s |

## Uruchomienie

### 1. Uruchom lokalny rejestr obrazów

```bash
docker run -d -p 5000:5000 --name registry registry:2
```

  ### 2. Zbuduj obrazy

    ```bash
    docker build -t product-backend:v1 ./backend
    docker build -t product-frontend:v1 ./frontend
```

### 3. Otaguj obrazy

```bash
docker tag product-backend:v1 localhost:5000/product-backend:v1
docker tag product-backend:v1 localhost:5000/product-backend:latest
docker tag product-frontend:v1 localhost:5000/product-frontend:v1
docker tag product-frontend:v1 localhost:5000/product-frontend:latest
```

### 4. Wypchnij obrazy do rejestru

```bash
docker push localhost:5000/product-backend:v1
docker push localhost:5000/product-backend:latest
docker push localhost:5000/product-frontend:v1
docker push localhost:5000/product-frontend:latest
```

### 5. Usuń lokalne obrazy

```bash
docker rmi product-backend:v1 product-frontend:v1 \
  localhost:5000/product-backend:v1 localhost:5000/product-backend:latest \
  localhost:5000/product-frontend:v1 localhost:5000/product-frontend:latest
```

### 6. Pobierz obrazy z rejestru

```bash
docker pull localhost:5000/product-backend:latest
docker pull localhost:5000/product-frontend:latest
```

### 7. Uruchom kontenery

```bash
docker network create product-net

docker run -d --name product-backend \
  --network product-net \
  --network-alias backend \
  localhost:5000/product-backend:latest

docker run -d --name product-frontend \
  --network product-net \
  -p 80:80 \
  localhost:5000/product-frontend:latest
```

Aplikacja dostępna pod adresem: http://localhost

## Weryfikacja działania

```bash
# Strona główna
curl -I http://localhost/

# Widok produktów (SPA fallback)
curl -I http://localhost/products

# Widok statystyk (SPA fallback)
curl -I http://localhost/stats

# Lista produktów z API
curl http://localhost/api/items

# Dodanie nowego produktu
curl -X POST http://localhost/api/items \
  -H "Content-Type: application/json" \
  -d '{"name": "Nowy produkt", "price": 49.99}'

# Statystyki — pierwszy request (MISS), drugi (HIT)
curl -I http://localhost/api/stats
curl -I http://localhost/api/stats
```

## Zatrzymanie i czyszczenie

```bash
docker stop product-frontend product-backend
docker rm product-frontend product-backend
docker network rm product-net
```
