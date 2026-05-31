use serde::{Deserialize, Serialize};
use thiserror::Error;

#[derive(Debug, Error, PartialEq, Eq)]
pub enum ModelError {
    #[error("server port must be between 1 and 65535")]
    InvalidServerPort,
    #[error("server address must not be empty")]
    EmptyServerAddress,
    #[error("deployment command must not be empty")]
    EmptyDeploymentCommand,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ProxyType {
    Traefik,
    Caddy,
    None,
}

/// Equivalent: app/Models/Server.php
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Server {
    pub id: String,
    pub name: String,
    pub ip: String,
    pub user: String,
    pub port: u16,
    pub team_id: String,
    pub proxy_type: ProxyType,
}

impl Server {
    pub fn new(
        id: impl Into<String>,
        name: impl Into<String>,
        ip: impl Into<String>,
        user: impl Into<String>,
        port: u16,
        team_id: impl Into<String>,
        proxy_type: ProxyType,
    ) -> Result<Self, ModelError> {
        let ip = ip.into();
        if ip.trim().is_empty() {
            return Err(ModelError::EmptyServerAddress);
        }

        if port == 0 {
            return Err(ModelError::InvalidServerPort);
        }

        Ok(Self {
            id: id.into(),
            name: name.into(),
            ip,
            user: user.into(),
            port,
            team_id: team_id.into(),
            proxy_type,
        })
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum DeploymentPhase {
    Queued,
    Started,
    Building,
    Pushing,
    Deploying,
    HealthChecking,
    Completed,
    Failed,
}

/// Equivalent: app/Jobs/ApplicationDeploymentJob.php
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct DeploymentJob {
    pub id: String,
    pub application_id: String,
    pub server_id: String,
    pub command: String,
    pub phase: DeploymentPhase,
}

impl DeploymentJob {
    pub fn queued(
        id: impl Into<String>,
        application_id: impl Into<String>,
        server_id: impl Into<String>,
        command: impl Into<String>,
    ) -> Result<Self, ModelError> {
        let command = command.into();
        if command.trim().is_empty() {
            return Err(ModelError::EmptyDeploymentCommand);
        }

        Ok(Self {
            id: id.into(),
            application_id: application_id.into(),
            server_id: server_id.into(),
            command,
            phase: DeploymentPhase::Queued,
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn server_rejects_empty_ip() {
        let result = Server::new(
            "srv_1",
            "primary",
            " ",
            "root",
            22,
            "team_1",
            ProxyType::Traefik,
        );

        assert_eq!(result, Err(ModelError::EmptyServerAddress));
    }

    #[test]
    fn server_serializes_proxy_type_in_snake_case() {
        let server = Server::new(
            "srv_1",
            "primary",
            "192.0.2.10",
            "root",
            22,
            "team_1",
            ProxyType::Traefik,
        )
        .expect("valid server");

        let json = serde_json::to_string(&server).expect("server serializes");
        assert!(json.contains(r#""proxy_type":"traefik""#));
    }

    #[test]
    fn deployment_job_requires_command() {
        let result = DeploymentJob::queued("dep_1", "app_1", "srv_1", " ");

        assert_eq!(result, Err(ModelError::EmptyDeploymentCommand));
    }
}
