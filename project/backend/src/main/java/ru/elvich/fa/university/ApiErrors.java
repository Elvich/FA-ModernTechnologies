package ru.elvich.fa.university;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.web.HttpMediaTypeNotSupportedException;
import org.springframework.web.HttpRequestMethodNotSupportedException;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
import org.springframework.web.servlet.resource.NoResourceFoundException;

@RestControllerAdvice
class ApiErrors {
    private static final Logger LOG = LoggerFactory.getLogger(ApiErrors.class);

    record ErrorBody(String message) {
    }

    @ExceptionHandler(ApiException.class)
    ResponseEntity<ErrorBody> apiError(ApiException error) {
        return response(error.status(), error.getMessage());
    }

    @ExceptionHandler(MethodArgumentNotValidException.class)
    ResponseEntity<ErrorBody> invalidBody(MethodArgumentNotValidException error) {
        String message = error.getBindingResult().getAllErrors().get(0).getDefaultMessage();
        return response(HttpStatus.BAD_REQUEST, message);
    }

    @ExceptionHandler({HttpMessageNotReadableException.class, MethodArgumentTypeMismatchException.class})
    ResponseEntity<ErrorBody> invalidRequest() {
        return response(HttpStatus.BAD_REQUEST, "Проверьте формат запроса и значения полей.");
    }

    @ExceptionHandler(HttpMediaTypeNotSupportedException.class)
    ResponseEntity<ErrorBody> invalidType() {
        return response(HttpStatus.UNSUPPORTED_MEDIA_TYPE, "Запрос должен быть в формате JSON.");
    }

    @ExceptionHandler(HttpRequestMethodNotSupportedException.class)
    ResponseEntity<ErrorBody> invalidMethod() {
        return response(HttpStatus.METHOD_NOT_ALLOWED, "Этот способ выполнения запроса недоступен.");
    }

    @ExceptionHandler(NoResourceFoundException.class)
    ResponseEntity<ErrorBody> notFound() {
        return response(HttpStatus.NOT_FOUND, "Запрошенный адрес не найден.");
    }

    @ExceptionHandler(AccessDeniedException.class)
    ResponseEntity<ErrorBody> forbidden() {
        return response(HttpStatus.FORBIDDEN, "У вас нет доступа к этому действию.");
    }

    @ExceptionHandler(Exception.class)
    ResponseEntity<ErrorBody> unexpected(Exception error) {
        LOG.error("Unhandled API error", error);
        return response(HttpStatus.INTERNAL_SERVER_ERROR, "Ошибка сервера. Повторите попытку позже.");
    }

    private ResponseEntity<ErrorBody> response(HttpStatus status, String message) {
        return ResponseEntity.status(status).body(new ErrorBody(message));
    }
}
