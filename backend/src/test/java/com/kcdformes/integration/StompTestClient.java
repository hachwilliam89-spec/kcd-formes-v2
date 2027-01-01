package com.kcdformes.integration;

import org.springframework.messaging.converter.JacksonJsonMessageConverter;
import org.springframework.messaging.simp.stomp.StompFrameHandler;
import org.springframework.messaging.simp.stomp.StompHeaders;
import org.springframework.messaging.simp.stomp.StompSession;
import org.springframework.messaging.simp.stomp.StompSessionHandlerAdapter;
import org.springframework.web.socket.WebSocketHttpHeaders;
import org.springframework.web.socket.client.standard.StandardWebSocketClient;
import org.springframework.web.socket.messaging.WebSocketStompClient;

import java.lang.reflect.Type;
import java.util.Map;
import java.util.concurrent.BlockingQueue;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.TimeUnit;
import java.util.function.IntSupplier;
import java.util.function.Predicate;

import static org.assertj.core.api.Assertions.assertThat;

/** Connexions STOMP réelles vers le serveur de test, partagées par les tests du multijoueur. */
class StompTestClient {

    private static final long TIMEOUT_SECONDS = 10;

    private final WebSocketStompClient client = new WebSocketStompClient(new StandardWebSocketClient());
    // Le port n'est connu qu'une fois le serveur de test démarré.
    private final IntSupplier port;

    StompTestClient(IntSupplier port) {
        this.port = port;
        client.setMessageConverter(new JacksonJsonMessageConverter());
    }

    void stop() {
        client.stop();
    }

    StompSession connect(String token) throws Exception {
        StompHeaders headers = new StompHeaders();
        headers.add("Authorization", "Bearer " + token);
        return client.connectAsync(url(), new WebSocketHttpHeaders(), headers,
                new StompSessionHandlerAdapter() { }).get(TIMEOUT_SECONDS, TimeUnit.SECONDS);
    }

    String url() {
        return "ws://localhost:" + port.getAsInt() + "/ws";
    }

    BlockingQueue<Map<String, Object>> subscribe(StompSession session, String destination) {
        BlockingQueue<Map<String, Object>> received = new LinkedBlockingQueue<>();
        session.subscribe(destination, new StompFrameHandler() {
            @Override
            public Type getPayloadType(StompHeaders headers) {
                return Map.class;
            }

            @Override
            @SuppressWarnings("unchecked")
            public void handleFrame(StompHeaders headers, Object payload) {
                received.add((Map<String, Object>) payload);
            }
        });
        return received;
    }

    /** Attend le premier message qui remplit la condition ; les autres sont ignorés. */
    Map<String, Object> await(BlockingQueue<Map<String, Object>> messages,
                                      Predicate<Map<String, Object>> condition) throws InterruptedException {
        long deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(TIMEOUT_SECONDS);
        while (true) {
            Map<String, Object> message = messages.poll(deadline - System.nanoTime(), TimeUnit.NANOSECONDS);
            assertThat(message).as("message attendu avant %d s", TIMEOUT_SECONDS).isNotNull();
            if (condition.test(message)) return message;
        }
    }

    /**
     * Envoie une action et la répète jusqu'à recevoir la réponse attendue : le serveur
     * traite les trames en parallèle, une réponse peut donc partir avant que
     * l'abonnement envoyé juste avant ne soit enregistré.
     */
    Map<String, Object> sendUntil(Predicate<Map<String, Object>> expected,
                                          BlockingQueue<Map<String, Object>> replies,
                                          Runnable action) throws InterruptedException {
        for (int attempt = 0; attempt < TIMEOUT_SECONDS; attempt++) {
            action.run();
            Map<String, Object> reply = replies.poll(1, TimeUnit.SECONDS);
            while (reply != null) {
                if (expected.test(reply)) return reply;
                reply = replies.poll(1, TimeUnit.SECONDS);
            }
        }
        throw new AssertionError("Aucune réponse attendue reçue");
    }
}
