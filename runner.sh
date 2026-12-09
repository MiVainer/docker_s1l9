#!/bin/bash
set -euo pipefail

# ============================================================
# Установка и регистрация GitLab Runner
# ============================================================

# --- Параметры (можно переопределить переменными окружения) ---
GITLAB_URL="${GITLAB_URL:-https://gitlab.com/}"
DOCKER_IMAGE="${DOCKER_IMAGE:-docker:27-cli}"
RUNNER_NAME="${RUNNER_NAME:-$(hostname)}"

# --- Проверка прав root ---
if [ "$(id -u)" -ne 0 ]; then
    echo "Ошибка: скрипт нужно запускать от root (или через sudo)." >&2
    exit 1
fi

# --- Получение токена ---
# Приоритет: переменная окружения RUNNER_TOKEN, затем файл /etc/gitlab-runner/token
if [ -n "${RUNNER_TOKEN:-}" ]; then
    echo "Использую токен из переменной окружения RUNNER_TOKEN."
elif [ -f /etc/gitlab-runner/token ]; then
    RUNNER_TOKEN=$(cat /etc/gitlab-runner/token)
    echo "Использую токен из файла /etc/gitlab-runner/token."
else
    echo "Ошибка: токен не найден." >&2
    echo "Задайте переменную RUNNER_TOKEN или создайте файл /etc/gitlab-runner/token." >&2
    exit 1
fi

if [ -z "$RUNNER_TOKEN" ]; then
    echo "Ошибка: токен пустой." >&2
    exit 1
fi

# --- Установка бинарника ---
echo "==> Установка gitlab-runner..."
curl -L --output /usr/local/bin/gitlab-runner \
  https://gitlab-runner-downloads.s3.amazonaws.com/latest/binaries/gitlab-runner-linux-amd64
chmod +x /usr/local/bin/gitlab-runner

# --- Создание пользователя (если ещё нет) ---
if ! id gitlab-runner &>/dev/null; then
    echo "==> Создание пользователя gitlab-runner..."
    useradd --comment 'GitLab Runner' --create-home gitlab-runner --shell /bin/bash
else
    echo "==> Пользователь gitlab-runner уже существует."
fi

# --- Установка и запуск сервиса ---
echo "==> Установка сервиса gitlab-runner..."
gitlab-runner install --user=gitlab-runner --working-directory=/home/gitlab-runner

echo "==> Запуск сервиса..."
gitlab-runner start
gitlab-runner status

# --- Регистрация раннера ---
echo "==> Регистрация раннера..."
gitlab-runner register --non-interactive \
  --url "$GITLAB_URL" \
  --token "$RUNNER_TOKEN" \
  --name "$RUNNER_NAME" \
  --executor "docker" \
  --docker-image "$DOCKER_IMAGE" \
  --docker-volumes "/var/run/docker.sock:/var/run/docker.sock"

echo "==> Готово. Раннер зарегистрирован."
gitlab-runner list