#!/bin/bash

set -Eeuo pipefail

# =========================
# Colores
# =========================
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# =========================
# Manejo de errores
# =========================
trap 'echo -e "${RED}Error en la línea $LINENO: comando \"$BASH_COMMAND\"${NC}"' ERR

echo -e "${BLUE}=== Creador de proyectos Django ===${NC}"

# =========================
# Inputs
# =========================
read -p "Nombre del proyecto (carpeta contenedora): " PROJECT_NAME
read -p "Ruta donde crear el proyecto: " BASE_PATH

# =========================
# Validaciones
# =========================
if [[ -z "$PROJECT_NAME" || -z "$BASE_PATH" ]]; then
    echo -e "${RED}El nombre del proyecto y la ruta no pueden estar vacíos.${NC}"
    exit 1
fi

PROJECT_PATH="$BASE_PATH/$PROJECT_NAME"

if [[ -d "$PROJECT_PATH" ]]; then
    echo -e "${RED}La carpeta $PROJECT_PATH ya existe. Abortando para evitar sobrescritura.${NC}"
    exit 1
fi

# =========================
# Creación del proyecto
# =========================
echo -e "${YELLOW}Creando carpeta del proyecto...${NC}"
mkdir -p "$PROJECT_PATH"
cd "$PROJECT_PATH"

echo -e "${YELLOW}Creando entorno virtual...${NC}"
python3 -m venv venv
source venv/bin/activate

echo -e "${YELLOW}Instalando dependencias...${NC}"
pip install --upgrade pip
pip install django djangorestframework djangorestframework-simplejwt

echo -e "${YELLOW}Creando proyecto Django (config)...${NC}"
django-admin startproject config .

# =========================
# Settings estructurados
# =========================
echo -e "${YELLOW}Configurando estructura de settings...${NC}"

mkdir -p config/settings
touch config/settings/__init__.py

cat << 'EOF' > config/settings/base.py
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent.parent.parent

SECRET_KEY = 'dev-secret-key'

DEBUG = False

ALLOWED_HOSTS = []

BASE_APPS = [
    'django.contrib.admin',
    'django.contrib.auth',
    'django.contrib.contenttypes',
    'django.contrib.sessions',
    'django.contrib.messages',
    'django.contrib.staticfiles',
]

THIRDS_APPS = [
    'rest_framework',
    'rest_framework.authtoken',
]

MAIN_APPS = []

INSTALLED_APPS = BASE_APPS + THIRDS_APPS + MAIN_APPS

MIDDLEWARE = [
    'django.middleware.security.SecurityMiddleware',
    'django.contrib.sessions.middleware.SessionMiddleware',
    'django.middleware.common.CommonMiddleware',
    'django.middleware.csrf.CsrfViewMiddleware',
    'django.contrib.auth.middleware.AuthenticationMiddleware',
    'django.contrib.messages.middleware.MessageMiddleware',
    'django.middleware.clickjacking.XFrameOptionsMiddleware',
]

ROOT_URLCONF = 'config.urls'

TEMPLATES = [
    {
        'BACKEND': 'django.template.backends.django.DjangoTemplates',
        'DIRS': [BASE_DIR / 'templates'],
        'APP_DIRS': True,
        'OPTIONS': {
            'context_processors': [
                'django.template.context_processors.debug',
                'django.template.context_processors.request',
                'django.contrib.auth.context_processors.auth',
                'django.contrib.messages.context_processors.messages',
            ],
        },
    },
]

WSGI_APPLICATION = 'config.wsgi.application'

DATABASES = {
    'default': {
        'ENGINE': 'django.db.backends.sqlite3',
        'NAME': BASE_DIR / 'db.sqlite3',
    }
}

LANGUAGE_CODE = 'es-ar'
TIME_ZONE = 'America/Argentina/Buenos_Aires'
USE_I18N = True
USE_TZ = True

STATIC_URL = 'static/'
DEFAULT_AUTO_FIELD = 'django.db.models.BigAutoField'
EOF

cat << 'EOF' > config/settings/dev.py
from .base import *

DEBUG = True
EOF

cat << 'EOF' > config/settings/prod.py
from .base import *

DEBUG = False
ALLOWED_HOSTS = ['your-domain.com']
EOF

rm config/settings.py

# =========================
# Ajustar manage.py
# =========================
sed -i "s/config.settings/config.settings.dev/" manage.py

# =========================
# Creación de apps
# =========================
echo -e "${YELLOW}== Creación de aplicaciones ==${NC}"

while true; do
    read -p "¿Querés crear una app? (s/n): " RESP
    [[ "$RESP" != "s" ]] && break

    read -p "Nombre de la app: " APP_NAME

    echo -e "${YELLOW}Creando app ${APP_NAME}...${NC}"
    python manage.py startapp "$APP_NAME"

    sed -i "/MAIN_APPS = \[/a\    '${APP_NAME}'," config/settings/base.py
done

# =========================
# Fin
# =========================
echo -e "${GREEN}Proyecto Django creado correctamente en:${NC} $PROJECT_PATH"
echo -e "${GREEN}Settings activos: config.settings.dev${NC}"

