
pipeline {
    agent any

    parameters {
        choice(name: 'GITHUB_REPO', choices: [
            '',
            '',
            '',
            '',
            '',
            '',
            ''
        ], description: 'Select the GitHub repository')

        choice(name: 'BRANCH_NAME', choices: [
            'release',
            'staging'
        ], description: 'Select the Git branch')

        string(name: 'AWS_ACCOUNT_ID', defaultValue: '123456789012', description: 'Enter AWS Account ID')
    }

    environment {
        SCANNER_HOME = tool 'SonarQube Scanner'
        REPO_URL = "https://github.com/reponame/${params.GITHUB_REPO}.git"
    }

    stages {

        stage('0. Set ECR Repo Name') {
    steps {
        script {
            if (params.GITHUB_REPO == '') {
                env.ECR_REPO_NAME = "-${params.BRANCH_NAME}"
            } else if (params.GITHUB_REPO == '') {
                env.ECR_REPO_NAME = "-${params.BRANCH_NAME}"
            } else {
                env.ECR_REPO_NAME = "${params.GITHUB_REPO.toLowerCase().replaceAll('_', '-')}-${params.BRANCH_NAME}"
            }

            echo "Using ECR repo: ${env.ECR_REPO_NAME}"
        }
    }
}


   
        stage('1. Checkout Code') {
            steps {
                checkout scmGit(
                    branches: [[name: "*/${params.BRANCH_NAME}"]],
                    userRemoteConfigs: [[
                        credentialsId: 'github_authentication',
                        url: "${REPO_URL}"
                    ]]
                )
            }
        }

        stage('2. SonarQube Analysis') {
            steps {
                withSonarQubeEnv('sonar-server') {
                    sh """
                    $SCANNER_HOME/bin/sonar-scanner \
                    -Dsonar.projectName=${params.GITHUB_REPO}-${params.BRANCH_NAME} \
                    -Dsonar.projectKey=${params.GITHUB_REPO}-${params.BRANCH_NAME}
                    """
                }
            }
        }

        stage('3. Quality Gate') {
            steps {
                script {
                    def qualityGate = waitForQualityGate(abortPipeline: false, credentialsId: 'sonar-token')
                    if (qualityGate.status != 'OK') {
                        echo "❌ Quality Gate failed: ${qualityGate.status}"
                        
                        mail to: '',
                            subject: "❌ SonarQube Quality Gate Failed - ${params.GITHUB_REPO}-${params.BRANCH_NAME} (Build #${env.BUILD_NUMBER})",
                            body: """\
                                    Hi team,

                                    SonarQube Quality Gate has **FAILED** for:

                                    📦 Project: ${params.GITHUB_REPO}
                                    🌿 Branch: ${params.BRANCH_NAME}
                                    🔢 Build:  #${env.BUILD_NUMBER}

                                    🔗 View the full report: ${env.BUILD_URL}

                                    Thanks,  
                                    Jenkins
                                    """
                    //   error("❌ Aborting build due to Quality Gate failure: ${qualityGate.status}")
                    }
                }
            }
        }

        stage('4. Trivy Scan') {
            steps {
                // Filesystem scan
                sh "trivy fs . > trivy-fs-scan.txt"
            }
        }

        stage('5. Build Docker Image') {
            steps {
                withCredentials([
                    string(credentialsId: 'aws_access_key', variable: 'AWS_ACCESS_KEY_ID'),
                    string(credentialsId: 'aws_secret_access_key', variable: 'AWS_SECRET_ACCESS_KEY')
                ]) {
                    script {


                        // Select the correct region based on branch
                        def regions = [
                            release: 'ap-south-1',
                            staging: 'ap-south-1'
                        ]
                        def region = regions[params.BRANCH_NAME]

                        // Pick the right S3 bucket
                        def buckets = [
                            default: [release: '', staging: '']
                        ]
                        def bucket = buckets.default[params.BRANCH_NAME]

                        // URLs for each service
                        def envURLs = [
                            release: [
                                : '',
                                : '',
                                : '',
                                : '',
                                : '',
                                : '',
                                : ''
                            ],
                            staging: [
                                : '',
                                : '',
                                : '',
                                : '',
                                : '',
                                : '',
                                : ''
                            ]
                        ]
                        def urls = envURLs[params.BRANCH_NAME]

                        // Build-time args depend on which repo you picked
                        def buildArgs = []
                        switch (params.GITHUB_REPO) {
                            case '':
                                buildArgs = [
                                    "--build-arg", "REACT_APP_LOCALHOST=https://${urls.teleradiologybackend}/api",
                                    "--build-arg", "REACT_APP_IMAGEVIEWERHOST=https://${urls.imageviewer}",
                                    "--build-arg", "REACT_APP_AWS_REGION=${region}",
                                    
                                ]
                                break

                            case '':
                                buildArgs = [
                                    "--build-arg", "REACT_APP_STS_FRONTEND=https://${urls.teleradiology}",
                                    "--build-arg", "REACT_APP_BACKEND_URL=https://${urls.teleradiologybackend}/api",
                                    "--build-arg", "REACT_APP_PATIENTVIEWERHOST=https://${urls.teleradiology}/patient-viewer"
                                ]
                                break

                            case '':
                                buildArgs = [
                                    "--build-arg", "REACT_APP_SERVER_DJANGO=https://${urls.serverbackend}/api",
                                    "--build-arg", "REACT_APP_IMAGEVIEWERHOST=https://${urls.imageviewer}/viewer"
                                ]
                                break

                            case '':
                               buildArgs = [
                                   "--build-arg", "REACT_APP_APIURL=https://${urls.}/send-email",
                                   "--build-arg", "REACT_APP_APIKEY=",
                                   "--build-arg", "REACT_APP_BASE_URL=https://${urls.teleradiology}/"
                               ]
                               break

                            case '':
                               buildArgs = []
                               break

                        }

                        // Join args into a single string of quoted values
                        def dockerArgs = buildArgs.collect { "'${it}'" }.join(' ')
                        sh "docker build --no-cache ${dockerArgs} -t ${env.ECR_REPO_NAME} ."
                    }
                }
            }
        }

        stage('5a. Trivy Image Scan') {
            steps {
              // After image build (stage 5)
                 sh "trivy image --exit-code 0 --format table --severity HIGH,CRITICAL ${env.ECR_REPO_NAME} > trivy-image-scan.txt"
            }
        }

        stage('5b. Show Trivy Summary in Console') {
            steps {
                script {
                    echo "\n===== 📦 Trivy Filesystem Summary ====="
                    sh 'grep -A 10 "Report Summary" trivy-fs-scan.txt || echo "No summary found."'

                    echo "\n===== 🐳 Trivy Image Scan Summary ====="
                    sh 'grep -A 20 "Report Summary" trivy-image-scan.txt || echo "No summary found."'

                    echo "\n===== 🚨 HIGH/CRITICAL Vulnerabilities ====="
                    sh '''
                      awk "/HIGH|CRITICAL/" trivy-image-scan.txt | tee trivy-critical-summary.txt
                    '''
                }
            }
        }

        stage('6. Create ECR repo') {
            steps {
                withCredentials([string(credentialsId: 'aws_access_key', variable: 'AWS_ACCESS_KEY'),
                                 string(credentialsId: 'aws_secret_access_key', variable: 'AWS_SECRET_KEY')]) {
                    script {
                        // get the same region value again
                        def regions = [ release: 'ap-south-1', staging: 'ap-south-1' ]
                        def region = regions[params.BRANCH_NAME]
                        sh """
                        aws configure set aws_access_key_id $AWS_ACCESS_KEY
                        aws configure set aws_secret_access_key $AWS_SECRET_KEY
                        aws ecr describe-repositories --repository-names ${env.ECR_REPO_NAME} --region ${region} || \
                        aws ecr create-repository --repository-name ${env.ECR_REPO_NAME} --region ${region}
                        """
                    }
                }
            }
        }

        stage('7. Login to ECR & tag image') {
            steps {
                withCredentials([string(credentialsId: 'aws_access_key', variable: 'AWS_ACCESS_KEY'),
                                 string(credentialsId: 'aws_secret_access_key', variable: 'AWS_SECRET_KEY')]) {
                    script {
                        def regions = [ release: 'ap-south-1', staging: 'ap-south-1' ]
                        def region = regions[params.BRANCH_NAME]
                        sh """
                        aws ecr get-login-password --region ${region} | docker login --username AWS --password-stdin ${params.AWS_ACCOUNT_ID}.dkr.ecr.${region}.amazonaws.com
                        docker tag ${env.ECR_REPO_NAME} ${params.AWS_ACCOUNT_ID}.dkr.ecr.${region}.amazonaws.com/${env.ECR_REPO_NAME}:${BUILD_NUMBER}
                        docker tag ${env.ECR_REPO_NAME} ${params.AWS_ACCOUNT_ID}.dkr.ecr.${region}.amazonaws.com/${env.ECR_REPO_NAME}:latest
                        """
                    }
                }
            }
        }

        stage('8. Push image to ECR') {
            steps {
                script {
                    def regions = [ release: 'ap-south-1', staging: 'ap-south-1' ]
                    def region = regions[params.BRANCH_NAME]
                    sh """
                    docker push ${params.AWS_ACCOUNT_ID}.dkr.ecr.${region}.amazonaws.com/${env.ECR_REPO_NAME}:${BUILD_NUMBER}
                    docker push ${params.AWS_ACCOUNT_ID}.dkr.ecr.${region}.amazonaws.com/${env.ECR_REPO_NAME}:latest
                    """
                }
            }
        }

        stage('9. Cleanup Images') {
            steps {
                script {
                    def regions = [ release: 'ap-south-1', staging: 'ap-south-1' ]
                    def region = regions[params.BRANCH_NAME]
                    sh """
                    docker rmi ${params.AWS_ACCOUNT_ID}.dkr.ecr.${region}.amazonaws.com/${env.ECR_REPO_NAME}:${BUILD_NUMBER}
                    docker rmi ${params.AWS_ACCOUNT_ID}.dkr.ecr.${region}.amazonaws.com/${env.ECR_REPO_NAME}:latest
                    docker images
                    """
                }
            }
        }

        stage('10. Approval to Deploy') {
            steps {
                input message: 'Approve deployment to ECS-Fargate?'
            }
        }

        stage('11. Deploy to ECS Fargate') {
            when {
                expression {
                    // Now allow release, staging, or terraForm to deploy
                    return params.BRANCH_NAME in ['release', 'staging'] &&
                           params.GITHUB_REPO in [
                               '',
                               '',
                               '',
                               '',
                               '',
                               '',
''

                            ]
                }
            }
            steps {
                script {
                    // a) Map branch → ECS cluster name
                    def clusterMap = [
                        release:   '',
                        staging:   ''
                    ]

                    // b) Map branch → AWS region
                    def regionMap = [
                        release:   'ap-south-1',
                        staging:   'ap-south-1'
                    ]

                    def clusterName = clusterMap[params.BRANCH_NAME]
                    def region      = regionMap[params.BRANCH_NAME]

                    // c) Map repo → ECS service name (unchanged)
                    def serviceMap = [
                        ''   : '',
                        ''  : '',
                        ''  : '',
                        ''      : '',
                        ''     : '',
                        ''                 : '',
    ''  : ''
                    ]
                    def serviceName = serviceMap[params.GITHUB_REPO]

                    // d) Perform the forced new deployment on the correct cluster
                    withCredentials([
                        string(credentialsId: 'aws_access_key',        variable: 'AWS_ACCESS_KEY_ID'),
                        string(credentialsId: 'aws_secret_access_key', variable: 'AWS_SECRET_ACCESS_KEY')
                    ]) {
                        sh """
                            aws configure set aws_access_key_id ${AWS_ACCESS_KEY_ID}
                            aws configure set aws_secret_access_key ${AWS_SECRET_ACCESS_KEY}

                            aws ecs update-service \\
                              --cluster ${clusterName} \\
                              --service ${serviceName} \\
                              --force-new-deployment \\
                              --region ${region}
                        """
                    }
                }
            }
        }
    }

    post {
        always {
            echo "===== Performing post-build cleanup ====="

            // 1) Prune Docker on the Jenkins node (remove stopped containers, dangling images, build cache, and unused images)
            sh 'docker system prune -af || true'

            // 2) Wipe out workspace files completely
            cleanWs()

            // 3) (Optional) Show disk usage for debugging
            sh 'df -h .'

            // 4) (Optional) Show remaining Docker images
            sh 'docker images || true'

            echo "===== Cleanup complete ====="
        }
        success {
            echo 'Build succeeded. Artifacts pushed, resources cleaned.'
        }
        failure {
            echo 'Build failed or was aborted. Cleaned up workspace and Docker resources anyway.'

            mail to: '',
             subject: "🚨 Build Failed: ${params.GITHUB_REPO}-${params.BRANCH_NAME} (Build #${env.BUILD_NUMBER})",
             body: """\
                    Hi team,

                    The Jenkins build has **FAILED** for:

                    📦 Repository: ${params.GITHUB_REPO}  
                    🌿 Branch:     ${params.BRANCH_NAME}  
                    🔢 Build #:    ${env.BUILD_NUMBER}

                    🔗 Build URL: ${env.BUILD_URL}

                    Please investigate.

                    Thanks,  
                    Jenkins
                    """
        }
    }
}