#!/bin/bash

set -Eeuo pipefail

# =========================
# Flags
# =========================
ENVIRONMENT="dev"
if [[ "${1:-}" == "--prod" ]]; then
    ENVIRONMENT="prod"
fi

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

echo -e "${BLUE}=== Creador de proyectos Django ($ENVIRONMENT) ===${NC}"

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
    echo -e "${RED}La carpeta $PROJECT_PATH ya existe.${NC}"
    exit 1
fi

# =========================
# Creación del proyecto
# =========================
mkdir -p "$PROJECT_PATH"
cd "$PROJECT_PATH"

virtualenv venv
source venv/bin/activate

pip install --upgrade pip
pip install django djangorestframework djangorestframework-simplejwt python-decouple

django-admin startproject config .

mkdir -p static templates media

# =========================
# .env
# =========================
cat << 'EOF' > .env
DJANGO_SECRET_KEY=changeme-super-secret
DJANGO_DEBUG=True
DJANGO_ALLOWED_HOSTS=127.0.0.1,localhost
DATABASE_URL=db.sqlite3
EOF

# =========================
# .gitignore
# =========================
cat << 'EOF' > .gitignore
venv/
.env
media/
__pycache__/
*.sqlite3
EOF

# =========================
# Settings
# =========================
mkdir -p config/settings
touch config/settings/__init__.py

cat << 'EOF' > config/settings/base.py
from pathlib import Path
from decouple import config, Csv
from datetime import timedelta

BASE_DIR = Path(__file__).resolve().parent.parent.parent

SECRET_KEY = config('DJANGO_SECRET_KEY')

DEBUG = config('DJANGO_DEBUG', cast=bool)

ALLOWED_HOSTS = config('DJANGO_ALLOWED_HOSTS', cast=Csv())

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

MAIN_APPS = [
]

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
ASGI_APPLICATION = 'config.asgi.application'

DATABASES = {
    'default': {
        'ENGINE': 'django.db.backends.sqlite3',
        'NAME': BASE_DIR / config('DATABASE_URL', default='db.sqlite3'),
    }
}


LANGUAGE_CODE = 'es-ar'
TIME_ZONE = 'America/Argentina/Buenos_Aires'
USE_I18N = True
USE_TZ = True

STATIC_URL = '/static/'
STATICFILES_DIRS = [BASE_DIR / 'static']
STATIC_ROOT = BASE_DIR / 'staticfiles'

MEDIA_URL = '/media/'
MEDIA_ROOT = BASE_DIR / 'media'

REST_FRAMEWORK = {
    'DEFAULT_AUTHENTICATION_CLASSES': (
        'rest_framework_simplejwt.authentication.JWTAuthentication',
    ),
}

SIMPLE_JWT = {
    'ACCESS_TOKEN_LIFETIME': timedelta(minutes=60),
    'REFRESH_TOKEN_LIFETIME': timedelta(days=1),
}

DEFAULT_AUTO_FIELD = 'django.db.models.BigAutoField'
EOF

cat << 'EOF' > config/settings/dev.py
from .base import *
DEBUG = True
EOF

cat << 'EOF' > config/settings/prod.py
from .base import *
DEBUG = False
EOF

rm config/settings.py

# =========================
# Settings activos
# =========================
sed -i "s/config.settings/config.settings.$ENVIRONMENT/" manage.py
sed -i "s/config.settings/config.settings.$ENVIRONMENT/" config/wsgi.py
sed -i "s/config.settings/config.settings.$ENVIRONMENT/" config/asgi.py

# =========================
# Apps
# =========================

mkdir -p apps

touch apps/__init__.py

while true; do
    read -p "¿Querés crear una app? (s/n): " RESP
    [[ "$RESP" != "s" ]] && break

    read -p "Nombre de la app: " APP_NAME
    
    python manage.py startapp "$APP_NAME" "apps/$APP_NAME"
    
    # Corregir apps.py (nombre completo del módulo)
    sed -i "s|name = '${APP_NAME}'|name = 'apps.${APP_NAME}'|" "apps/$APP_NAME/apps.py"

    # Registra apps.py
    sed -i "/MAIN_APPS = \[/a\    'apps.${APP_NAME}'," config/settings/base.py
done

echo -e "${GREEN}Proyecto Django listo (${ENVIRONMENT})${NC}"

