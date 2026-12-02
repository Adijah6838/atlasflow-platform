import com.sun.net.httpserver.HttpServer;
import com.sun.net.httpserver.HttpHandler;
import com.sun.net.httpserver.HttpExchange;
import java.io.*;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;

public class RulesEngine {

    public static void main(String[] args) throws IOException {
        HttpServer server = HttpServer.create(new InetSocketAddress(8085), 0);
        server.createContext("/api/rules/validate", new ValidateHandler());
        server.createContext("/health", exchange -> {
            String response = "{\"status\": \"ok\", \"service\": \"java-rules\"}";
            sendResponse(exchange, 200, response);
        });
        
        server.setExecutor(null);
        server.start();
        System.out.println("⚖️ Java Logistics Rules Engine listening on http://127.0.0.1:8085");
    }

    static class ValidateHandler implements HttpHandler {
        @Override
        public void handle(HttpExchange exchange) throws IOException {
            if (!"POST".equals(exchange.getRequestMethod())) {
                sendResponse(exchange, 405, "{\"error\": \"Method Not Allowed\"}");
                return;
            }

            InputStream is = exchange.getRequestBody();
            String body = new String(is.readAllBytes(), StandardCharsets.UTF_8);
            
            // Remove all whitespace to make parsing robust against formatting
            String cleanBody = body.replaceAll("\\s", "");

            boolean hasCapacity = cleanBody.contains("\"has_capacity\":true");
            boolean timeWindowValid = cleanBody.contains("\"time_window_valid\":true");
            boolean driverAvailable = cleanBody.contains("\"driver_available\":true");

            boolean isValid = hasCapacity && timeWindowValid && driverAvailable;
            
            StringBuilder reasons = new StringBuilder();
            if (!hasCapacity) reasons.append("Vehicle capacity exceeded. ");
            if (!timeWindowValid) reasons.append("Delivery time window missed. ");
            if (!driverAvailable) reasons.append("Driver is unavailable. ");

            String response = String.format(
                "{\"valid\": %b, \"reasons\": \"%s\"}",
                isValid,
                isValid ? "All rules passed." : reasons.toString().trim()
            );

            sendResponse(exchange, 200, response);
        }
    }

    private static void sendResponse(HttpExchange exchange, int statusCode, String response) throws IOException {
        exchange.getResponseHeaders().set("Content-Type", "application/json");
        byte[] bytes = response.getBytes(StandardCharsets.UTF_8);
        exchange.sendResponseHeaders(statusCode, bytes.length);
        OutputStream os = exchange.getResponseBody();
        os.write(bytes);
        os.close();
    }
}