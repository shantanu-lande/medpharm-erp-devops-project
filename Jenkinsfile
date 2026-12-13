pipeline {
    agent any
    parameters {
        string(name: 'APP_REPO_URL', defaultValue: 'https://github.com/shubhamkalsait/medpharm-erp.git', description: 'Application source repository URL')
        string(name: 'APP_REPO_BRANCH', defaultValue: 'main', description: 'Application source branch')
    }
    environment {
        MAVEN_IMAGE   = 'maven:3.9-eclipse-temurin-17'
        NODE_IMAGE    = 'node:20-alpine'
        SCANNER_IMAGE = 'sonarsource/sonar-scanner-cli:latest'
        TRIVY_IMAGE   = 'aquasec/trivy:latest'
        DOCKERHUB_ORG = 'shantanu1903'
        IMAGE_TAG     = "1.0.${BUILD_NUMBER}"
        EC2_HOST      = credentials('ec2-host')
        EC2_USER      = 'ubuntu'
        COMPOSE_DIR   = '/home/ubuntu/medpharm-erp-devops/deployment/compose'
    }
    stages {
        stage('Checkout') {
            steps {
                echo "=== Checking out application source from ${params.APP_REPO_URL} (${params.APP_REPO_BRANCH}) into app/ ==="
                checkout([
                    $class: 'GitSCM',
                    branches: [[name: "*/${params.APP_REPO_BRANCH}"]],
                    extensions: [
                        [$class: 'RelativeTargetDirectory', relativeTargetDir: 'app'],
                        [$class: 'CloneOption', depth: 1, noTags: true, shallow: true]
                    ],
                    userRemoteConfigs: [[url: params.APP_REPO_URL]]
                ])
            }
        }
        stage('Build & Test Backend Services') {
            steps {
                sh '''
                    UID_GID="$(id -u):$(id -g)"
                    mkdir -p /var/jenkins_home/.m2
                    for svc in user-service product-service order-service; do
                        echo "=== Building and testing ${svc} ==="
                        docker run --rm --volumes-from jenkins -e MAVEN_CONFIG=/var/jenkins_home/.m2 -u "${UID_GID}" -w "${WORKSPACE}/app/${svc}" ${MAVEN_IMAGE} mvn clean package -Dmaven.repo.local=/var/jenkins_home/.m2/repository
                    done
                '''
            }
        }
        stage('Build Frontend') {
            steps {
                withCredentials([file(credentialsId: 'frontend-env-production', variable: 'FRONTEND_ENV_FILE')]) {
                    sh '''
                        UID_GID="$(id -u):$(id -g)"
                        cp "${FRONTEND_ENV_FILE}" app/frontend/.env.production
                        trap 'rm -f app/frontend/.env.production' EXIT
                        echo "=== Building React frontend ==="
                        docker run --rm --volumes-from jenkins -e npm_config_cache=/tmp/.npm -u "${UID_GID}" -w "${WORKSPACE}/app/frontend" ${NODE_IMAGE} sh -c "npm ci && npm run build"
                    '''
                }
            }
        }
        stage('SonarQube Analysis') {
            steps {
                withSonarQubeEnv('SonarQube') {
                    sh '''
                        UID_GID="$(id -u):$(id -g)"
                        echo "=== Running SonarQube static code analysis ==="
                        docker run --rm --network devops-net --volumes-from jenkins -e SONAR_USER_HOME=/var/jenkins_home/.sonar -u "${UID_GID}" -w "${WORKSPACE}" ${SCANNER_IMAGE} -Dsonar.host.url="${SONAR_HOST_URL}" -Dsonar.token="${SONAR_AUTH_TOKEN}" -Dsonar.projectVersion="${IMAGE_TAG}" -Dsonar.working.directory="${WORKSPACE}/.scannerwork"
                    '''
                }
            }
        }
        stage('Quality Gate') {
            steps {
                timeout(time: 3, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }
        stage('Build & Trivy Scan Images') {
            steps {
                sh '''
                    set -e
                    docker run --rm -v trivy-cache:/cache --entrypoint sh ${TRIVY_IMAGE} -c "[ -f /cache/db/trivy.db ] || trivy --cache-dir /cache image --download-db-only"
                    for svc in user-service product-service order-service; do
                        IMAGE_NAME="${DOCKERHUB_ORG}/medpharm-erp-${svc}"
                        docker build -f "deployment/docker/${svc}.Dockerfile" -t "${IMAGE_NAME}:1.0" -t "${IMAGE_NAME}:${IMAGE_TAG}" "app/${svc}"
                        echo "=== Scanning ${IMAGE_NAME}:${IMAGE_TAG} with Trivy ==="
                        docker run --rm -v /var/run/docker.sock:/var/run/docker.sock -v trivy-cache:/cache ${TRIVY_IMAGE} --cache-dir /cache image --scanners vuln --pkg-types os --skip-db-update --severity HIGH,CRITICAL --exit-code 0 "${IMAGE_NAME}:${IMAGE_TAG}"
                    done
                    FRONTEND_IMAGE="${DOCKERHUB_ORG}/medpharm-erp-frontend"
                    docker build -f "deployment/docker/frontend.Dockerfile" -t "${FRONTEND_IMAGE}:1.0" -t "${FRONTEND_IMAGE}:${IMAGE_TAG}" .
                    echo "=== Scanning ${FRONTEND_IMAGE}:${IMAGE_TAG} with Trivy ==="
                    docker run --rm -v /var/run/docker.sock:/var/run/docker.sock -v trivy-cache:/cache ${TRIVY_IMAGE} --cache-dir /cache image --scanners vuln --pkg-types os --skip-db-update --severity HIGH,CRITICAL --exit-code 0 "${FRONTEND_IMAGE}:${IMAGE_TAG}"
                '''
            }
        }
        stage('Push Docker Images') {
            steps {
                withCredentials([usernamePassword(credentialsId: 'dockerhub-credentials', usernameVariable: 'DOCKER_USER', passwordVariable: 'DOCKER_PASS')]) {
                    sh '''
                        set -e
                        echo "${DOCKER_PASS}" | docker login -u "${DOCKER_USER}" --password-stdin
                        trap 'docker logout' EXIT
                        for svc in user-service product-service order-service frontend; do
                            IMAGE_NAME="${DOCKERHUB_ORG}/medpharm-erp-${svc}"
                            docker push "${IMAGE_NAME}:1.0"
                            docker push "${IMAGE_NAME}:${IMAGE_TAG}"
                        done
                    '''
                }
            }
        }
        stage('Deploy to AWS EC2') {
            steps {
                withCredentials([file(credentialsId: 'ec2-ssh-key', variable: 'EC2_KEY')]) {
                    sh '''
                        set -e
                        TMP_KEY=$(mktemp /tmp/ec2-key.XXXXXX)
                        cp "${EC2_KEY}" "${TMP_KEY}" && chmod 600 "${TMP_KEY}"
                        trap 'rm -f "${TMP_KEY}"' EXIT
                        ssh -i "${TMP_KEY}" -o StrictHostKeyChecking=accept-new "${EC2_USER}@${EC2_HOST}" "set -e && cd ${COMPOSE_DIR} && docker compose pull && docker compose up -d --remove-orphans && docker image prune -f"
                    '''
                }
            }
        }
        stage('Health Check') {
            steps {
                withCredentials([file(credentialsId: 'ec2-ssh-key', variable: 'EC2_KEY')]) {
                    sh '''
                        set -e
                        TMP_KEY=$(mktemp /tmp/ec2-key.XXXXXX)
                        cp "${EC2_KEY}" "${TMP_KEY}" && chmod 600 "${TMP_KEY}"
                        trap 'rm -f "${TMP_KEY}"' EXIT
                        ssh -i "${TMP_KEY}" -o StrictHostKeyChecking=accept-new "${EC2_USER}@${EC2_HOST}" 'for i in 1 2 3 4 5 6; do curl -fsS http://localhost:3000/health | grep -q "OK" && echo "Frontend /health OK!" && exit 0; sleep 5; done; exit 1'
                    '''
                }
            }
        }
    }
    post {
        always {
            sh '''
                for svc in user-service product-service order-service frontend; do
                    docker rmi "${DOCKERHUB_ORG}/medpharm-erp-${svc}:${IMAGE_TAG}" 2>/dev/null || true
                done
                docker image prune -f
            '''
        }
    }
}
