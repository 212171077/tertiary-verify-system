package com.tertiary.verify.e2e;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.ResultSet;
import java.sql.Statement;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.env.EnvironmentPostProcessor;
import org.springframework.core.Ordered;
import org.springframework.core.env.ConfigurableEnvironment;

/** Runs before the application context (and Hibernate schema generation) exists. */
public class E2eDatabaseGuard implements EnvironmentPostProcessor, Ordered {
  @Override public int getOrder() { return Ordered.LOWEST_PRECEDENCE; }

  @Override public void postProcessEnvironment(ConfigurableEnvironment env, SpringApplication app) {
    String run = env.getProperty("TV_E2E_RUN_ID", "");
    String url = env.getProperty("spring.datasource.url", "");
    String user = env.getProperty("spring.datasource.username", "");
    String password = env.getProperty("spring.datasource.password", "");
    // Allow composed db host or loopback for isolated validation only; block URL overrides
    // with multiple hosts, credentials, alternate schemas, or arbitrary connection parameters.
    if (!env.acceptsProfiles("e2e") || !run.matches("[a-z0-9-]{8,80}")
        || !url.matches("jdbc:mysql://(db:3306|127\\.0\\.0\\.1:[0-9]{1,5})/tertiary_verify_e2e\\?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC")
        || !"tv_e2e".equals(user) || !"tv_e2e_db_only".equals(password)) {
      throw new IllegalStateException("E2E database refused: requires the dedicated test profile, schema and credentials");
    }
    String host = env.getProperty("TV_E2E_SMTP_HOST", "mailpit");
    if (!"mailpit".equals(host) && !"127.0.0.1".equals(host)) {
      throw new IllegalStateException("E2E SMTP must be local Mailpit");
    }
    try (Connection c = DriverManager.getConnection(url, user, password);
         Statement query = c.createStatement();
         ResultSet rs = query.executeQuery("SELECT run_id, DATABASE() FROM e2e_guard")) {
      if (!rs.next() || !run.equals(rs.getString(1)) || !"tertiary_verify_e2e".equals(rs.getString(2)) || rs.next()) {
        throw new IllegalStateException("E2E database marker mismatch");
      }
    } catch (Exception e) {
      throw new IllegalStateException("E2E database guard failed before schema generation", e);
    }
  }
}
