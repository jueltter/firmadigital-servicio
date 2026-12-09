################################################################################

# Create a stage for building the application artifact.
FROM docker.io/library/maven:3.9.2-eclipse-temurin-17 AS package

WORKDIR /build

# Copy the project descriptor
COPY minka-firmadigital-servicio/pom.xml ./pom.xml

# Download dependencies
RUN --mount=type=secret,id=maven-settings \
    --mount=type=cache,target=/root/.m2/repository \
    mvn -B dependency:copy -Dartifact=org.postgresql:postgresql:42.2.2 -DoutputDirectory=. \
    && mvn -B -s /run/secrets/maven-settings dependency:get \
    -DremoteRepositories=maven-repository::default::https://maven.pkg.github.com/jueltter/firmadigital-libreria \
    -Dartifact=ec.gob.firmadigital:libreria:5.2.0-SNAPSHOT \
    && mvn -B dependency:go-offline -DskipTests

# Copy the source code
COPY minka-firmadigital-servicio/src ./src

# Change configuration for Payara Micro
COPY .devops/image-build/persistence.xml src/main/resources/META-INF/persistence.xml
COPY .devops/image-build/orm.xml src/main/resources/META-INF/orm.xml
RUN find src/main/java -type f -name "*.java" -exec sed -i 's|lookup = "java:/FirmaDigitalDS"|lookup = "java/FirmaDigitalDS"|g' {} +
COPY .devops/image-build/SecurityProviderInitializer.java src/main/java/ec/gob/firmadigital/servicio/SecurityProviderInitializer.java

# Build the application artifact
RUN --mount=type=cache,target=/root/.m2/repository \
    mvn -B package -DskipTests

################################################################################

# Final stage.
FROM docker.io/payara/micro:6.2025.11-jdk17

USER payara

# Set the timezone environment variable
ENV TZ=America/Guayaquil

# Copy the post-boot.asadmin configuration file
COPY --chown=payara:payara .devops/image-build/post-boot.asadmin /opt/payara/post-boot.asadmin

# Copy postgresql JDBC driver and explicitly grant ownership to payara
COPY --from=package --chown=payara:payara build/postgresql-42.2.2.jar /opt/payara/lib/postgresql-42.2.2.jar

# Copy the native Java health check script
COPY --chown=payara:payara .devops/image-build/HealthCheck.java /opt/payara/HealthCheck.java

# Copy the compiled WAR file
COPY --from=package --chown=payara:payara build/target/servicio.war /opt/payara/deployments/servicio.war

# Pass arguments to the default Payara Micro entrypoint
CMD ["--addJars", "/opt/payara/lib/postgresql-42.2.2.jar", "--postbootcommandfile", "/opt/payara/post-boot.asadmin", "--deploy", "/opt/payara/deployments/servicio.war"]