# Secret Santa — etapa 3

API local para un solo juego: registro de participantes y comprobación de PostgreSQL.

## Versiones

- Java 21.
- Maven 3.10.2 (el equipo del usuario ya lo tiene instalado).
- Spring Boot 4.2.0.
- Flyway 12.11.0 y pgJDBC 42.7.14, gestionados por Spring Boot.
- PostgreSQL 18 en Neon Free, o la versión soportada elegida al crear el proyecto.

La etapa 3 no despliega recursos AWS. Neon sigue en su plan gratuito dentro de sus cuotas.
La API escucha solamente en 127.0.0.1. La autenticación se añade en la etapa 4,
y el sorteo y SMTP en la etapa 6. Todavía no es una API lista para publicar.

## Arranque en Windows 11 / PowerShell

Abre PowerShell en la carpeta que contiene `pom.xml`.
Sustituye los cuatro placeholders por los valores de Connect en Neon.
Los dos hosts deben pertenecer a la misma rama, base de datos y compute.

```powershell
$env:DB_URL = "jdbc:postgresql://<HOST_POOLER>:5432/<BASE>?sslmode=verify-full&sslfactory=org.postgresql.ssl.DefaultJavaSSLFactory"
$env:DB_MIGRATION_URL = "jdbc:postgresql://<HOST_DIRECTO>:5432/<BASE>?sslmode=verify-full&sslfactory=org.postgresql.ssl.DefaultJavaSSLFactory"
```

`HOST_POOLER` es el hostname con Connection pooling activado. `HOST_DIRECTO` es el
hostname con Connection pooling desactivado. `BASE` normalmente es `neondb`.
No pegues la cadena completa que contiene usuario o contraseña dentro de estas URLs.
`verify-full` verifica el hostname del servidor y su certificado; la fábrica SSL
seleccionada utiliza el almacén de confianza de Java.

Ejecuta este bloque por separado y completa la solicitud interactiva de contraseña:

```powershell
$dbCredential = Get-Credential -UserName "<USUARIO_NEON>" -Message "Credenciales PostgreSQL de Neon"
$env:DB_USERNAME = $dbCredential.UserName
$env:DB_PASSWORD = $dbCredential.GetNetworkCredential().Password
Remove-Variable dbCredential
```

La contraseña no se escribe en el historial de comandos ni en archivos del proyecto.
Las variables de entorno duran durante esta sesión de PowerShell y se heredan al
proceso Java. Al cerrar la terminal tendrás que volver a introducirlas.

Ahora compila y ejecuta:

```powershell
mvn test
mvn spring-boot:run
```

Flyway aplica `V1__create_participant.sql` una sola vez y registra el resultado en
`flyway_schema_history`. No ejecutes manualmente esa migración desde SQL Editor.
Si se aplicó correctamente, conserva ese archivo sin cambios; las siguientes
modificaciones se harán con migraciones V2, V3, etc.

## Verificación de esta etapa

En otra ventana de PowerShell:

```powershell
curl.exe -i http://127.0.0.1:8080/health
```

Resultado esperado: HTTP 200 y JSON `{"status":"UP","database":"UP"}`
(el orden de las propiedades puede variar). El endpoint ejecuta `SELECT 1`.

En SQL Editor de Neon:

```sql
SELECT version, description, success
FROM flyway_schema_history
ORDER BY installed_rank;

SELECT COUNT(*) AS participants FROM participant;
```

Resultado esperado: migración 1 aplicada, `success = true` y cero participantes
en una base de datos nueva. La primera apertura tras inactividad puede tardar.

## Contrato HTTP implementado

| Método | Ruta | Resultado |
| --- | --- | --- |
| GET | `/health` | 200 si PostgreSQL responde; 503 si no está disponible. |
| POST | `/participants` | 201 con el UUID del participante. |

Cuerpo de registro (los ejemplos no se insertan automáticamente):

```json
{"name":"Ana","email":"ana@example.com","giftWish":"Un libro"}
```

- Nombre obligatorio, hasta 100 caracteres.
- Correo obligatorio, formato de email, hasta 254 caracteres.
- Regalo deseado obligatorio, hasta 500 caracteres.
- Se eliminan espacios de los extremos; el correo se guarda en minúsculas.
- Un índice único de PostgreSQL rechaza correos duplicados, incluso ante peticiones concurrentes.
- 400 para datos inválidos o JSON incorrecto; 409 para email repetido; 503 para errores de acceso a la base de datos.
- Las respuestas de error no incluyen consultas SQL, mensajes internos del motor ni credenciales.

Las pruebas HTTP usan MockMvc y una base de datos simulada: validan el contrato,
la normalización y el manejo de errores. No sustituyen la prueba real con Neon.
Todavía no ingreses los participantes reales: primero añadiremos el código de invitación.

## Si falla

1. `Could not resolve placeholder` o URL incorrecta: vuelve a definir las cuatro variables
   en la misma terminal que ejecuta Maven y reemplaza los placeholders.
2. `password authentication failed`: confirma rol y contraseña en Neon Connect y vuelve
   a introducirlos con Get-Credential. Ambos hosts deben pertenecer a la misma base.
3. `PKIX path building failed`: confirma el hostname y la hora del equipo; actualiza el
   parche de tu JDK manteniendo Java 21 para disponer de un almacén de CA actualizado.
   Conserva la verificación TLS. Para puerto 8080 ocupado, define `$env:PORT = "8081"`.

## Diseño de esta etapa

JDBC evita añadir un ORM a una tabla sencilla. Los parámetros `?` evitan concatenar
datos del usuario en SQL. Flyway deja la estructura versionada y reproducible.
El pool de aplicación se limita a dos conexiones y puede bajar a cero conexiones inactivas.
La aplicación usa el pooler de Neon y Flyway utiliza la conexión directa.
La autorización y los límites se implementarán antes del despliegue público.

## Fuentes verificadas

- https://docs.spring.io/spring-boot/system-requirements.html
- https://docs.spring.io/spring-boot/how-to/data-initialization.html
- https://docs.spring.io/spring-boot/appendix/dependency-versions/coordinates.html
- https://jdbc.postgresql.org/documentation/ssl/
- https://neon.com/docs/connect/connect-from-any-app

## Código completo por archivo

Este código corresponde únicamente a la etapa 3.

### .gitignore

```text
target/
.env
.env.*
!.env.example
*.log
.idea/
*.iml
.vscode/
```

### pom.xml

```xml
<?xml version="1.0" encoding="UTF-8"?>
<project xmlns="http://maven.apache.org/POM/4.0.0"
         xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:schemaLocation="http://maven.apache.org/POM/4.0.0 https://maven.apache.org/xsd/maven-4.0.0.xsd">
    <modelVersion>4.0.0</modelVersion>
    <parent>
        <groupId>org.springframework.boot</groupId>
        <artifactId>spring-boot-starter-parent</artifactId>
        <version>4.2.0</version>
        <relativePath/>
    </parent>
    <groupId>com.example</groupId>
    <artifactId>secret-santa</artifactId>
    <version>0.0.1-SNAPSHOT</version>
    <properties>
        <java.version>21</java.version>
    </properties>
    <dependencies>
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-webmvc</artifactId>
        </dependency>
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-validation</artifactId>
        </dependency>
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-jdbc</artifactId>
        </dependency>
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-flyway</artifactId>
        </dependency>
        <dependency>
            <groupId>org.flywaydb</groupId>
            <artifactId>flyway-database-postgresql</artifactId>
        </dependency>
        <dependency>
            <groupId>org.postgresql</groupId>
            <artifactId>postgresql</artifactId>
            <scope>runtime</scope>
        </dependency>
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-test</artifactId>
            <scope>test</scope>
        </dependency>
    </dependencies>
    <build>
        <plugins>
            <plugin>
                <groupId>org.springframework.boot</groupId>
                <artifactId>spring-boot-maven-plugin</artifactId>
            </plugin>
        </plugins>
    </build>
</project>
```

### src/main/java/com/example/secretsanta/ApiExceptionHandler.java

```java
package com.example.secretsanta;

import org.springframework.dao.DataAccessException;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ProblemDetail;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

@RestControllerAdvice
public class ApiExceptionHandler {
    @ExceptionHandler(DuplicateKeyException.class)
    public ProblemDetail duplicateEmail() {
        return ProblemDetail.forStatusAndDetail(
                HttpStatus.CONFLICT, "Email already registered.");
    }

    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ProblemDetail invalidFields() {
        return ProblemDetail.forStatusAndDetail(HttpStatus.BAD_REQUEST,
                "Provide a name (1-100 characters), a valid email (up to 254 characters), "
                        + "and a giftWish (1-500 characters).");
    }

    @ExceptionHandler(HttpMessageNotReadableException.class)
    public ProblemDetail invalidJson() {
        return ProblemDetail.forStatusAndDetail(
                HttpStatus.BAD_REQUEST, "Request body must be valid JSON.");
    }

    @ExceptionHandler(DataAccessException.class)
    public ProblemDetail databaseUnavailable() {
        return ProblemDetail.forStatusAndDetail(
                HttpStatus.SERVICE_UNAVAILABLE, "Database unavailable. Try again later.");
    }
}
```

### src/main/java/com/example/secretsanta/HealthController.java

```java
package com.example.secretsanta;

import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class HealthController {
    private final JdbcTemplate jdbc;

    public HealthController(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @GetMapping("/health")
    public Map<String, String> health() {
        jdbc.queryForObject("SELECT 1", Integer.class);
        return Map.of("status", "UP", "database", "UP");
    }
}
```

### src/main/java/com/example/secretsanta/ParticipantController.java

```java
package com.example.secretsanta;

import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class ParticipantController {
    private final ParticipantRepository repository;

    public ParticipantController(ParticipantRepository repository) {
        this.repository = repository;
    }

    @PostMapping("/participants")
    @ResponseStatus(HttpStatus.CREATED)
    public RegistrationResponse register(@Valid @RequestBody RegistrationRequest request) {
        return new RegistrationResponse(repository.register(request));
    }

    public record RegistrationResponse(UUID id) { }
}
```

### src/main/java/com/example/secretsanta/ParticipantRepository.java

```java
package com.example.secretsanta;

import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

@Repository
public class ParticipantRepository {
    private final JdbcTemplate jdbc;

    public ParticipantRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public UUID register(RegistrationRequest request) {
        UUID id = UUID.randomUUID();
        jdbc.update("""
                INSERT INTO participant (id, name, email, gift_wish)
                VALUES (?, ?, ?, ?)
                """, id, request.name(), request.email(), request.giftWish());
        return id;
    }
}
```

### src/main/java/com/example/secretsanta/RegistrationRequest.java

```java
package com.example.secretsanta;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.util.Locale;

public record RegistrationRequest(
        @NotBlank @Size(max = 100) String name,
        @NotBlank @Email @Size(max = 254) String email,
        @NotBlank @Size(max = 500) String giftWish) {

    public RegistrationRequest {
        name = name == null ? null : name.strip();
        email = email == null ? null : email.strip().toLowerCase(Locale.ROOT);
        giftWish = giftWish == null ? null : giftWish.strip();
    }
}
```

### src/main/java/com/example/secretsanta/SecretSantaApplication.java

```java
package com.example.secretsanta;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;

@SpringBootApplication
public class SecretSantaApplication {
    public static void main(String[] args) {
        SpringApplication.run(SecretSantaApplication.class, args);
    }
}
```

### src/main/resources/application.properties

```properties
spring.application.name=secret-santa

server.address=127.0.0.1
server.port=${PORT:8080}
server.error.include-message=never
server.error.include-stacktrace=never
server.error.include-binding-errors=never
spring.output.ansi.enabled=never

spring.datasource.url=${DB_URL}
spring.datasource.username=${DB_USERNAME}
spring.datasource.password=${DB_PASSWORD}
spring.datasource.hikari.maximum-pool-size=2
spring.datasource.hikari.minimum-idle=0
spring.datasource.hikari.connection-timeout=30000
spring.datasource.hikari.idle-timeout=30000

spring.flyway.url=${DB_MIGRATION_URL}
spring.flyway.user=${DB_USERNAME}
spring.flyway.password=${DB_PASSWORD}
spring.flyway.clean-disabled=true
```

### src/main/resources/db/migration/V1__create_participant.sql

```sql
CREATE TABLE participant (
    id UUID PRIMARY KEY,
    name VARCHAR(100) NOT NULL CHECK (btrim(name) <> ''),
    email VARCHAR(254) NOT NULL CHECK (btrim(email) <> ''),
    gift_wish VARCHAR(500) NOT NULL CHECK (btrim(gift_wish) <> ''),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE UNIQUE INDEX participant_email_unique ON participant (lower(email));
```

### src/test/java/com/example/secretsanta/ApiContractTest.java

```java
package com.example.secretsanta;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.not;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.MediaType;
import org.springframework.jdbc.CannotGetJdbcConnectionException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

class ApiContractTest {
    private JdbcTemplate jdbc;
    private MockMvc mvc;

    @BeforeEach
    void setup() {
        jdbc = mock(JdbcTemplate.class);
        mvc = MockMvcBuilders.standaloneSetup(
                        new ParticipantController(new ParticipantRepository(jdbc)),
                        new HealthController(jdbc))
                .setControllerAdvice(new ApiExceptionHandler())
                .build();
    }

    @Test
    void registersParticipantAndNormalizesEmail() throws Exception {
        mvc.perform(post("/participants").contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"name":" Ana ","email":" ANA@EXAMPLE.COM ","giftWish":" Libro "}
                                """))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id").isNotEmpty());
        verify(jdbc).update(anyString(), any(UUID.class), eq("Ana"),
                eq("ana@example.com"), eq("Libro"));
    }

    @Test
    void rejectsInvalidFields() throws Exception {
        mvc.perform(post("/participants").contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"name":" ","email":"invalid","giftWish":" "}
                                """))
                .andExpect(status().isBadRequest());
    }

    @Test
    void rejectsMalformedJson() throws Exception {
        mvc.perform(post("/participants").contentType(MediaType.APPLICATION_JSON)
                        .content("{broken"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void duplicateEmailDoesNotLeakDatabaseDetails() throws Exception {
        when(jdbc.update(anyString(), any(), any(), any(), any()))
                .thenThrow(new DuplicateKeyException("private-database-detail"));
        mvc.perform(post("/participants").contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"name":"Ana","email":"ana@example.com","giftWish":"Libro"}
                                """))
                .andExpect(status().isConflict())
                .andExpect(content().string(not(containsString("private-database-detail"))));
    }

    @Test
    void healthChecksDatabase() throws Exception {
        when(jdbc.queryForObject("SELECT 1", Integer.class)).thenReturn(1);
        mvc.perform(get("/health"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("UP"))
                .andExpect(jsonPath("$.database").value("UP"));
    }

    @Test
    void healthReportsDatabaseOutageWithoutLeakingDetails() throws Exception {
        when(jdbc.queryForObject("SELECT 1", Integer.class))
                .thenThrow(new CannotGetJdbcConnectionException("private-database-detail"));
        mvc.perform(get("/health"))
                .andExpect(status().isServiceUnavailable())
                .andExpect(content().string(not(containsString("private-database-detail"))));
    }
}
```

### src/test/resources/mockito-extensions/org.mockito.plugins.MockMaker

```text
mock-maker-subclass
```
