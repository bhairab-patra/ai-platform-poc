# -------------------------------------------------------
# Multi-stage build — keeps the final image small
# Stage 1: build the jar with Maven
# Stage 2: run with a slim JRE only image
# -------------------------------------------------------

FROM maven:3.9.10-eclipse-temurin-17-noble AS build
WORKDIR /workspace

COPY pom.xml .
# Download deps first (cached layer — only re-runs when pom.xml changes)
RUN mvn dependency:go-offline -q

COPY src ./src
RUN mvn package -DskipTests -q

# -------------------------------------------------------
# Stage 2 — runtime image
# -------------------------------------------------------
FROM eclipse-temurin:17-jre-alpine AS runtime

WORKDIR /app

# Non-root user for security
RUN addgroup -S appgroup && adduser -S appuser -G appgroup
USER appuser

COPY --from=build /workspace/target/admin-hub-poc-*.jar app.jar

EXPOSE 8080

ENTRYPOINT ["java", \
  "-XX:+UseContainerSupport", \
  "-XX:MaxRAMPercentage=75.0", \
  "-Djava.security.egd=file:/dev/./urandom", \
  "-jar", "app.jar"]
