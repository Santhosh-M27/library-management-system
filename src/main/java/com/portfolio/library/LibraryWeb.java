package com.portfolio.library;

import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;
import tools.jackson.databind.json.JsonMapper;

import java.io.IOException;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.sql.SQLException;
import java.util.HashMap;
import java.util.Map;
import java.util.concurrent.Executors;

final class LibraryWeb {
    private final LibraryService library;
    private final JsonMapper json = JsonMapper.builder().build();
    private final String proxyToken = System.getenv().getOrDefault("LIBRARY_PROXY_TOKEN", "");

    LibraryWeb(LibraryService library) {
        this.library = library;
    }

    void start(int port) throws IOException {
        if (!proxyToken.isEmpty() && proxyToken.length() < 32) {
            throw new IllegalArgumentException("Use at least 32 characters for LIBRARY_PROXY_TOKEN.");
        }
        String bindAddress = proxyToken.isEmpty() ? "127.0.0.1" : "0.0.0.0";
        HttpServer server = HttpServer.create(new InetSocketAddress(InetAddress.getByName(bindAddress), port), 0);
        server.createContext("/", this::handle);
        server.setExecutor(Executors.newFixedThreadPool(6));
        server.start();
        System.out.println("Library website is ready at http://127.0.0.1:" + server.getAddress().getPort());
    }

    private void handle(HttpExchange exchange) throws IOException {
        try (exchange) {
            var headers = exchange.getResponseHeaders();
            headers.set("Cache-Control", "no-store");
            headers.set("X-Content-Type-Options", "nosniff");
            headers.set("Content-Security-Policy", "default-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'self'");

            try {
                String path = exchange.getRequestURI().getPath();
                String method = exchange.getRequestMethod();
                if (method.equals("GET") && path.equals("/api/health")) {
                    sendJson(exchange, 200, Map.of("status", "UP"));
                    return;
                }
                if (!(proxyToken.isEmpty() ? localHost(exchange) : trustedProxy(exchange))) {
                    throw new WebError(403, "Use the configured library website.");
                }
                if (method.equals("GET") && !path.startsWith("/api/")) {
                    servePage(exchange, path);
                } else if (method.equals("GET")) {
                    sendJson(exchange, 200, read(exchange, path));
                } else if (method.equals("POST") && path.startsWith("/api/")) {
                    sendJson(exchange, 200, write(path, parametersFromForm(exchange)));
                } else {
                    throw new WebError(405, "That HTTP method is unavailable.");
                }
            } catch (WebError error) {
                sendJson(exchange, error.status(), Map.of("message", error.getMessage()));
            } catch (IllegalArgumentException error) {
                sendJson(exchange, 400, Map.of("message", error.getMessage()));
            } catch (SQLException error) {
                String state = String.valueOf(error.getSQLState());
                if (state.equals("45000")) {
                    sendJson(exchange, 409, Map.of("message", error.getMessage()));
                } else if (state.equals("23000")) {
                    sendJson(exchange, 409, Map.of("message", "A duplicate value or a linked record prevents this change."));
                } else {
                    System.err.println("Library database error with SQL state " + state);
                    sendJson(exchange, 503, Map.of("message", "The library database could not complete this request."));
                }
            }
        }
    }

    private boolean localHost(HttpExchange exchange) {
        String host = exchange.getRequestHeaders().getFirst("Host");
        int port = exchange.getLocalAddress().getPort();
        return ("127.0.0.1:" + port).equals(host) || ("localhost:" + port).equals(host)
            || (port == 80 && ("127.0.0.1".equals(host) || "localhost".equals(host)));
    }

    private boolean trustedProxy(HttpExchange exchange) {
        String provided = exchange.getRequestHeaders().getFirst("X-App-Proxy-Token");
        return provided != null && MessageDigest.isEqual(proxyToken.getBytes(StandardCharsets.UTF_8),
            provided.getBytes(StandardCharsets.UTF_8));
    }

    private Object read(HttpExchange exchange, String path) throws SQLException {
        var query = parameters(exchange.getRequestURI().getRawQuery());
        return switch (path) {
            case "/api/dashboard" -> Map.of(
                "books", library.books(""),
                "members", library.members().stream().map(LibraryWeb::memberData).toList(),
                "loans", library.report(2), "overdue", library.report(3));
            case "/api/books" -> library.books(query.getOrDefault("q", ""));
            case "/api/reports" -> library.report(number(query, "Report", "report"));
            default -> throw new WebError(404, "The requested page was not found.");
        };
    }

    private Map<String, String> write(String path, Map<String, String> values) throws SQLException {
        String action = values.getOrDefault("action", "");
        String message = switch (path) {
            case "/api/books" -> switch (action) {
                case "add" -> "Book #" + library.add(book(values, 0)) + " added.";
                case "edit" -> { library.update(book(values, id(values, "id"))); yield "Book updated."; }
                case "delete" -> { library.delete(id(values, "id")); yield "Book deleted."; }
                default -> throw new WebError(400, "Choose a book action.");
            };
            case "/api/members" -> switch (action) {
                case "add" -> "Member #" + library.register(member(values, 0)) + " registered.";
                case "edit" -> { library.update(member(values, id(values, "id"))); yield "Member updated."; }
                case "status" -> {
                    String status = field(values, "status");
                    if (!status.equals("ACTIVE") && !status.equals("INACTIVE")) throw new WebError(400, "Choose a valid membership status.");
                    library.setStatus(id(values, "id"), Member.Status.valueOf(status));
                    yield "Membership updated.";
                }
                default -> throw new WebError(400, "Choose a member action.");
            };
            case "/api/circulation" -> switch (action) {
                case "issue" -> "Book issued as loan #" + library.issue(id(values, "book"), id(values, "member"),
                    number(values, "Loan period", "days")) + ".";
                case "return" -> { library.returnLoan(id(values, "id")); yield "Book returned."; }
                default -> throw new WebError(400, "Choose a lending action.");
            };
            default -> throw new WebError(404, "The requested page was not found.");
        };
        return Map.of("message", message);
    }

    private static Map<String, String> parametersFromForm(HttpExchange exchange) throws IOException {
        var headers = exchange.getRequestHeaders();
        String host = headers.getFirst("Host");
        String origin = headers.getFirst("Origin");
        if (!"dashboard".equals(headers.getFirst("X-Library-Request"))
                || (origin != null && !("http://" + host).equals(origin))) {
            throw new WebError(403, "Submit changes from the local library website.");
        }
        String type = headers.getFirst("Content-Type");
        if (type == null || !type.split(";", 2)[0].strip().equalsIgnoreCase("application/x-www-form-urlencoded")) {
            throw new WebError(415, "Submit form fields using URL encoding.");
        }
        byte[] bytes = exchange.getRequestBody().readNBytes(16_385);
        if (bytes.length > 16_384) throw new WebError(413, "The submitted form is too large.");
        return parameters(new String(bytes, StandardCharsets.UTF_8));
    }

    private static Map<String, String> parameters(String raw) {
        Map<String, String> result = new HashMap<>();
        if (raw == null || raw.isEmpty()) return result;
        for (String entry : raw.split("&")) {
            String[] parts = entry.split("=", 2);
            result.put(URLDecoder.decode(parts[0], StandardCharsets.UTF_8),
                parts.length == 2 ? URLDecoder.decode(parts[1], StandardCharsets.UTF_8) : "");
        }
        return result;
    }

    private static Book book(Map<String, String> fields, long id) {
        return new Book(id, field(fields, "isbn"), field(fields, "title"), field(fields, "author"),
            field(fields, "category"), field(fields, "publisher"), number(fields, "Total copies", "copies"), 0);
    }

    private static Member member(Map<String, String> fields, long id) {
        return new Member(id, field(fields, "name"), field(fields, "email"), field(fields, "phone"), null, null);
    }

    private static Map<String, Object> memberData(Member member) {
        return Map.of("id", member.id(), "name", member.name(), "email", member.email(), "phone", member.phone(),
            "registered", member.registered().toString(), "status", member.status().name());
    }

    private static String field(Map<String, String> fields, String name) {
        return fields.getOrDefault(name, "");
    }

    private static int number(Map<String, String> fields, String label, String name) {
        try {
            return Integer.parseInt(field(fields, name));
        } catch (NumberFormatException error) {
            throw new WebError(400, label + " must be a whole number.");
        }
    }

    private static long id(Map<String, String> fields, String name) {
        try {
            return Long.parseLong(field(fields, name));
        } catch (NumberFormatException error) {
            throw new WebError(400, "Choose a valid " + (name.equals("id") ? "record" : name) + ".");
        }
    }

    private static void servePage(HttpExchange exchange, String path) throws IOException {
        String filename = switch (path) {
            case "/" -> "index.html";
            case "/library.css" -> "library.css";
            case "/library.js" -> "library.js";
            default -> throw new WebError(404, "The requested page was not found.");
        };
        String type = switch (filename) {
            case "library.css" -> "text/css";
            case "library.js" -> "text/javascript";
            default -> "text/html";
        };
        try (var resource = LibraryWeb.class.getResourceAsStream("/web/" + filename)) {
            if (resource == null) throw new IOException("Missing packaged resource " + filename);
            send(exchange, 200, type, resource.readAllBytes());
        }
    }

    private void sendJson(HttpExchange exchange, int code, Object value) throws IOException {
        send(exchange, code, "application/json", json.writeValueAsBytes(value));
    }

    private static void send(HttpExchange exchange, int code, String type, byte[] bytes) throws IOException {
        exchange.getResponseHeaders().set("Content-Type", type + "; charset=utf-8");
        exchange.sendResponseHeaders(code, bytes.length);
        exchange.getResponseBody().write(bytes);
    }

    private static final class WebError extends RuntimeException {
        private final int status;

        WebError(int status, String message) {
            super(message);
            this.status = status;
        }

        int status() {
            return status;
        }
    }
}
