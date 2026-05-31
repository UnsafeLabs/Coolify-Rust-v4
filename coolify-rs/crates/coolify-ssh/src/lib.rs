use serde::{Deserialize, Serialize};
use std::time::Duration;
use thiserror::Error;

#[derive(Debug, Error, PartialEq, Eq)]
pub enum SshConfigError {
    #[error("pool must allow at least one connection")]
    EmptyPool,
    #[error("idle timeout must be longer than command timeout")]
    IdleTimeoutTooShort,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct SshPoolConfig {
    pub max_connections: usize,
    pub idle_timeout_secs: u64,
    pub command_timeout_secs: u64,
}

impl Default for SshPoolConfig {
    fn default() -> Self {
        Self {
            max_connections: 20,
            idle_timeout_secs: 300,
            command_timeout_secs: 30,
        }
    }
}

impl SshPoolConfig {
    pub fn validate(&self) -> Result<(), SshConfigError> {
        if self.max_connections == 0 {
            return Err(SshConfigError::EmptyPool);
        }

        if self.idle_timeout_secs > self.command_timeout_secs {
            return Ok(());
        }

        Err(SshConfigError::IdleTimeoutTooShort)
    }

    pub fn command_timeout(&self) -> Duration {
        Duration::from_secs(self.command_timeout_secs)
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct SshCommandLog {
    pub command: String,
    pub exit_code: i32,
    pub duration_ms: u128,
    pub stdout_bytes: usize,
    pub stderr_bytes: usize,
}

impl SshCommandLog {
    pub fn succeeded(&self) -> bool {
        self.exit_code == 0
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RetryBackoff {
    attempts: u8,
    base_delay: Duration,
}

impl RetryBackoff {
    pub fn three_attempts() -> Self {
        Self {
            attempts: 3,
            base_delay: Duration::from_secs(1),
        }
    }

    pub fn delays(&self) -> Vec<Duration> {
        (0..self.attempts)
            .map(|attempt| self.base_delay * 2_u32.pow(u32::from(attempt)))
            .collect()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn default_pool_matches_coolify_timeout_targets() {
        let config = SshPoolConfig::default();

        assert_eq!(config.max_connections, 20);
        assert_eq!(config.command_timeout(), Duration::from_secs(30));
        assert!(config.validate().is_ok());
    }

    #[test]
    fn rejects_zero_sized_pool() {
        let config = SshPoolConfig {
            max_connections: 0,
            ..SshPoolConfig::default()
        };

        assert_eq!(config.validate(), Err(SshConfigError::EmptyPool));
    }

    #[test]
    fn rejects_idle_timeout_shorter_than_command_timeout() {
        let config = SshPoolConfig {
            idle_timeout_secs: 10,
            command_timeout_secs: 30,
            ..SshPoolConfig::default()
        };

        assert_eq!(config.validate(), Err(SshConfigError::IdleTimeoutTooShort));
    }

    #[test]
    fn uses_required_exponential_backoff() {
        let delays = RetryBackoff::three_attempts().delays();

        assert_eq!(
            delays,
            [
                Duration::from_secs(1),
                Duration::from_secs(2),
                Duration::from_secs(4)
            ]
        );
    }
}
