#!/bin/bash

# Appeals Semantic Search - Development Environment Setup Script

set -e

echo "🚀 Setting up Appeals Semantic Search development environment..."

# Check Python version
echo "📋 Checking Python version..."
if ! command -v python3.11 &> /dev/null; then
    echo "❌ Python 3.11+ is required but not found."
    echo "Please install Python 3.11 or higher."
    exit 1
fi

PYTHON_VERSION=$(python3.11 --version | cut -d' ' -f2)
echo "✅ Found Python $PYTHON_VERSION"

# Create virtual environment
echo "📦 Creating virtual environment..."
python3.11 -m venv venv
echo "✅ Virtual environment created"

# Activate virtual environment
echo "🔧 Activating virtual environment..."
source venv/bin/activate

# Upgrade pip
echo "⬆️  Upgrading pip..."
pip install --upgrade pip

# Install dependencies
echo "📥 Installing Python dependencies..."
pip install -r requirements.txt
echo "✅ Dependencies installed"

# Copy environment template
if [ ! -f .env ]; then
    echo "📝 Creating .env file from template..."
    cp .env.example .env
    echo "✅ .env file created - please edit with your configuration"
else
    echo "ℹ️  .env file already exists"
fi

# Check Docker
echo "🐳 Checking Docker..."
if ! command -v docker &> /dev/null; then
    echo "⚠️  Docker not found. Please install Docker to run local PostgreSQL."
else
    echo "✅ Docker is installed"
    
    # Start PostgreSQL
    echo "🗄️  Starting PostgreSQL with pgvector..."
    docker-compose up -d postgres
    
    # Wait for PostgreSQL to be ready
    echo "⏳ Waiting for PostgreSQL to be ready..."
    sleep 5
    
    echo "✅ PostgreSQL is running"
fi

echo ""
echo "✨ Setup complete!"
echo ""
echo "Next steps:"
echo "1. Edit .env file with your configuration"
echo "2. Activate virtual environment: source venv/bin/activate"
echo "3. Run database migrations: python backend/db/migrations.py"
echo "4. Start the backend: uvicorn backend.main:app --reload"
echo "5. Access API docs at: http://localhost:8000/docs"
echo ""
