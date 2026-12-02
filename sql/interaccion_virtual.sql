-- MySQL 8 / AWS RDS. Ejecutar como usuario con permisos DDL y CREATE ROUTINE.

-- Instalación limpia: falla si la base ya existe; no elimina datos.


CREATE DATABASE interaccion_virtual CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;

USE interaccion_virtual;

SET time_zone = '+00:00';


CREATE TABLE tipos_objetos (

 id_tipo_objeto TINYINT UNSIGNED PRIMARY KEY, nombre VARCHAR(50) NOT NULL UNIQUE, descripcion VARCHAR(150)

);


CREATE TABLE contenedores (

 id_contenedor TINYINT UNSIGNED PRIMARY KEY, id_tipo_objeto TINYINT UNSIGNED NOT NULL UNIQUE, nombre VARCHAR(50) NOT NULL,

 FOREIGN KEY(id_tipo_objeto) REFERENCES tipos_objetos(id_tipo_objeto)

);


CREATE TABLE intentos (

 id_intento BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY, fecha_hora_inicio DATETIME(3) NOT NULL,

 fecha_hora_fin DATETIME(3), total_objetos SMALLINT UNSIGNED NOT NULL DEFAULT 20,

 estado ENUM('EN_CURSO','FINALIZADO','CANCELADO') NOT NULL DEFAULT 'EN_CURSO', token_hash CHAR(64) NOT NULL,

 INDEX ix_inicio(fecha_hora_inicio,id_intento)

);


CREATE TABLE objetos (

 id_objeto BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY, id_intento BIGINT UNSIGNED NOT NULL,

 id_tipo_objeto TINYINT UNSIGNED NOT NULL, codigo VARCHAR(30) NOT NULL,

 UNIQUE(id_intento,codigo), UNIQUE(id_intento,id_objeto),

 FOREIGN KEY(id_intento) REFERENCES intentos(id_intento), FOREIGN KEY(id_tipo_objeto) REFERENCES tipos_objetos(id_tipo_objeto)

);


CREATE TABLE eventos_clasificacion (

 id_evento BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY, id_intento BIGINT UNSIGNED NOT NULL,

 id_objeto BIGINT UNSIGNED NOT NULL, id_contenedor TINYINT UNSIGNED NOT NULL,

 es_correcto BOOLEAN NOT NULL, fecha_hora DATETIME(3) NOT NULL, tiempo_transcurrido_ms BIGINT UNSIGNED NOT NULL,

 clave_evento CHAR(36) NOT NULL, acierto_unico BIGINT UNSIGNED GENERATED ALWAYS AS (IF(es_correcto,id_objeto,NULL)) STORED,

 UNIQUE(id_intento,clave_evento), UNIQUE(acierto_unico), INDEX ix_objeto(id_objeto),

 FOREIGN KEY(id_intento,id_objeto) REFERENCES objetos(id_intento,id_objeto), FOREIGN KEY(id_contenedor) REFERENCES contenedores(id_contenedor)

);


CREATE TABLE resultados_contenedor (

 id_resultado BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY, id_intento BIGINT UNSIGNED NOT NULL,

 id_contenedor TINYINT UNSIGNED NOT NULL, total_esperado SMALLINT UNSIGNED NOT NULL,

 fecha_primer_acierto DATETIME(3), fecha_finalizacion DATETIME(3), UNIQUE(id_intento,id_contenedor),

 FOREIGN KEY(id_intento) REFERENCES intentos(id_intento), FOREIGN KEY(id_contenedor) REFERENCES contenedores(id_contenedor)

);


INSERT INTO tipos_objetos VALUES (1,'Esfera','Figura esférica'),(2,'Cubo','Seis caras cuadradas'),(3,'Pirámide','Figura piramidal'),(4,'Prisma hexagonal','Bases hexagonales');


INSERT INTO contenedores VALUES (1,1,'Esferas'),(2,2,'Cubos'),(3,3,'Pirámides'),(4,4,'Prismas hexagonales');


CREATE VIEW vw_resumen_intentos AS

SELECT i.id_intento,i.fecha_hora_inicio,i.fecha_hora_fin,i.estado,i.total_objetos,

 COALESCE(e.aciertos,0) aciertos,COALESCE(e.errores,0) errores,

 ROUND(100*COALESCE(e.aciertos,0)/i.total_objetos,2) progreso,

 ROUND(100*e.aciertos/NULLIF(e.aciertos+e.errores,0),2) precision_pct,

 GREATEST(0,TIMESTAMPDIFF(MICROSECOND,i.fecha_hora_inicio,COALESCE(i.fecha_hora_fin,UTC_TIMESTAMP(3))) DIV 1000) tiempo_transcurrido_ms

FROM intentos i LEFT JOIN (SELECT id_intento,SUM(es_correcto=1) aciertos,SUM(es_correcto=0) errores FROM eventos_clasificacion GROUP BY id_intento) e ON e.id_intento=i.id_intento;


CREATE VIEW vw_dashboard_contenedores AS

SELECT r.id_intento,r.id_contenedor,c.nombre,r.total_esperado,

 COALESCE(e.aciertos,0) aciertos,COALESCE(e.errores,0) errores,

 ROUND(100*COALESCE(e.aciertos,0)/r.total_esperado,2) progreso,

 r.fecha_primer_acierto,r.fecha_finalizacion,

 CASE WHEN r.fecha_finalizacion IS NOT NULL THEN TIMESTAMPDIFF(MICROSECOND,i.fecha_hora_inicio,r.fecha_finalizacion) DIV 1000 END tiempo_finalizacion_ms

FROM resultados_contenedor r JOIN contenedores c USING(id_contenedor) JOIN intentos i USING(id_intento)

LEFT JOIN (SELECT id_intento,id_contenedor,SUM(es_correcto=1) aciertos,SUM(es_correcto=0) errores FROM eventos_clasificacion GROUP BY id_intento,id_contenedor) e ON e.id_intento=r.id_intento AND e.id_contenedor=r.id_contenedor;


CREATE VIEW vw_historico_eventos AS

SELECT e.id_evento,e.id_intento,e.clave_evento,o.codigo,t.nombre tipo_objeto,c.nombre contenedor,e.es_correcto,e.fecha_hora,e.tiempo_transcurrido_ms

FROM eventos_clasificacion e JOIN objetos o ON o.id_objeto=e.id_objeto JOIN tipos_objetos t ON t.id_tipo_objeto=o.id_tipo_objeto JOIN contenedores c ON c.id_contenedor=e.id_contenedor;


DELIMITER $$


CREATE PROCEDURE sp_iniciar_intento(IN p_token_hash CHAR(64), OUT p_id BIGINT UNSIGNED)

BEGIN

 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

 IF p_token_hash IS NULL OR p_token_hash NOT REGEXP '^[0-9a-fA-F]{64}$' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Hash inválido'; END IF;

 START TRANSACTION;

 INSERT INTO intentos(fecha_hora_inicio,token_hash) VALUES(UTC_TIMESTAMP(3),LOWER(p_token_hash));

 SET p_id=LAST_INSERT_ID();

 INSERT INTO objetos(id_intento,id_tipo_objeto,codigo)

 SELECT p_id,t.id_tipo_objeto,CONCAT(ELT(t.id_tipo_objeto,'ESF','CUB','PIR','HEX'),'-0',n.n) FROM tipos_objetos t CROSS JOIN (SELECT 1 n UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4 UNION ALL SELECT 5) n;

 INSERT INTO resultados_contenedor(id_intento,id_contenedor,total_esperado) SELECT p_id,id_contenedor,5 FROM contenedores;

 COMMIT;

END$$


CREATE PROCEDURE sp_registrar_clasificacion(IN p_id BIGINT UNSIGNED, IN p_token VARCHAR(255), IN p_codigo VARCHAR(30), IN p_contenedor TINYINT UNSIGNED, IN p_clave CHAR(36))

proc: BEGIN

 DECLARE v_estado VARCHAR(20); DECLARE v_hash CHAR(64); DECLARE v_inicio,v_fecha DATETIME(3); DECLARE v_obj BIGINT UNSIGNED; DECLARE v_tipo,v_acepta TINYINT UNSIGNED; DECLARE v_ok BOOLEAN; DECLARE v_evento BIGINT UNSIGNED;

 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

 START TRANSACTION;

 SELECT estado,token_hash,fecha_hora_inicio INTO v_estado,v_hash,v_inicio FROM intentos WHERE id_intento=p_id FOR UPDATE;

 IF v_hash IS NULL OR p_token IS NULL OR v_hash<>SHA2(p_token,256) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Intento o token inválido'; END IF;

 IF p_clave IS NULL OR IS_UUID(p_clave)=0 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='UUID inválido'; END IF;

 SELECT MAX(id_evento) INTO v_evento FROM eventos_clasificacion WHERE id_intento=p_id AND clave_evento=p_clave;

 IF v_evento IS NOT NULL THEN

 IF NOT EXISTS(SELECT 1 FROM eventos_clasificacion e JOIN objetos o USING(id_objeto) WHERE e.id_evento=v_evento AND o.codigo=p_codigo AND e.id_contenedor=p_contenedor) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='UUID reutilizado con otros datos'; END IF;

 COMMIT; SELECT * FROM vw_historico_eventos WHERE id_evento=v_evento; LEAVE proc; END IF;

 IF v_estado<>'EN_CURSO' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Intento cerrado'; END IF;

 SELECT id_objeto,id_tipo_objeto INTO v_obj,v_tipo FROM objetos WHERE id_intento=p_id AND codigo=p_codigo;

 SELECT id_tipo_objeto INTO v_acepta FROM contenedores WHERE id_contenedor=p_contenedor;

 IF v_obj IS NULL OR v_acepta IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Objeto o contenedor inválido'; END IF;

 IF EXISTS(SELECT 1 FROM eventos_clasificacion WHERE id_objeto=v_obj AND es_correcto=1) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Objeto ya clasificado'; END IF;

 SET v_ok=(v_tipo=v_acepta); SET v_fecha=UTC_TIMESTAMP(3);

 INSERT INTO eventos_clasificacion(id_intento,id_objeto,id_contenedor,es_correcto,fecha_hora,tiempo_transcurrido_ms,clave_evento) VALUES(p_id,v_obj,p_contenedor,v_ok,v_fecha,GREATEST(0,TIMESTAMPDIFF(MICROSECOND,v_inicio,v_fecha) DIV 1000),p_clave);

 SET v_evento=LAST_INSERT_ID();

 IF v_ok THEN

 UPDATE resultados_contenedor SET fecha_primer_acierto=COALESCE(fecha_primer_acierto,v_fecha),fecha_finalizacion=IF((SELECT COUNT(*) FROM eventos_clasificacion WHERE id_intento=p_id AND id_contenedor=p_contenedor AND es_correcto=1)=total_esperado,v_fecha,NULL) WHERE id_intento=p_id AND id_contenedor=p_contenedor;

 END IF;

 COMMIT; SELECT * FROM vw_historico_eventos WHERE id_evento=v_evento;

END$$


CREATE PROCEDURE sp_finalizar_intento(IN p_id BIGINT UNSIGNED, IN p_token VARCHAR(255))

BEGIN

 DECLARE v_hash CHAR(64); DECLARE v_estado VARCHAR(20); DECLARE v_total INT;

 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

 START TRANSACTION;

 SELECT token_hash,estado,total_objetos INTO v_hash,v_estado,v_total FROM intentos WHERE id_intento=p_id FOR UPDATE;

 IF v_hash IS NULL OR p_token IS NULL OR v_hash<>SHA2(p_token,256) OR v_estado NOT IN ('EN_CURSO','FINALIZADO') THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Intento o token inválido'; END IF;

 IF (SELECT COUNT(*) FROM eventos_clasificacion WHERE id_intento=p_id AND es_correcto=1)<>v_total THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Faltan objetos'; END IF;

 UPDATE intentos SET estado='FINALIZADO',fecha_hora_fin=COALESCE(fecha_hora_fin,UTC_TIMESTAMP(3)) WHERE id_intento=p_id;

 COMMIT; SELECT * FROM vw_resumen_intentos WHERE id_intento=p_id;

END$$


CREATE PROCEDURE sp_cancelar_intento(IN p_id BIGINT UNSIGNED, IN p_token VARCHAR(255))

BEGIN

 DECLARE v_hash CHAR(64); DECLARE v_estado VARCHAR(20);

 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

 START TRANSACTION;

 SELECT token_hash,estado INTO v_hash,v_estado FROM intentos WHERE id_intento=p_id FOR UPDATE;

 IF v_hash IS NULL OR p_token IS NULL OR v_hash<>SHA2(p_token,256) OR v_estado NOT IN ('EN_CURSO','CANCELADO') THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Intento o token inválido'; END IF;

 UPDATE intentos SET estado='CANCELADO',fecha_hora_fin=COALESCE(fecha_hora_fin,UTC_TIMESTAMP(3)) WHERE id_intento=p_id;

 COMMIT; SELECT * FROM vw_resumen_intentos WHERE id_intento=p_id;

END$$


CREATE PROCEDURE sp_obtener_dashboard(IN p_id BIGINT UNSIGNED)

BEGIN

 SELECT * FROM vw_resumen_intentos WHERE id_intento=p_id;

 SELECT * FROM vw_dashboard_contenedores WHERE id_intento=p_id ORDER BY id_contenedor;

END$$


CREATE PROCEDURE sp_obtener_ultimos_intentos()

BEGIN SELECT * FROM vw_resumen_intentos ORDER BY fecha_hora_inicio DESC,id_intento DESC LIMIT 10; END$$


CREATE PROCEDURE sp_obtener_historico_eventos(IN p_id BIGINT UNSIGNED)

BEGIN SELECT * FROM vw_historico_eventos WHERE id_intento=p_id ORDER BY id_evento DESC; END$$


DELIMITER ;


-- Datos sintéticos: 10 intentos. Tokens de prueba deliberadamente inutilizables por los alumnos.

-- Se insertan directamente para simular tiempos pasados coherentes.

START TRANSACTION;


INSERT INTO intentos(id_intento,fecha_hora_inicio,fecha_hora_fin,estado,token_hash)

SELECT n, UTC_TIMESTAMP(3)-INTERVAL (11-n)*5 MINUTE,

 IF(n=10,NULL,UTC_TIMESTAMP(3)-INTERVAL ((11-n)*300-180) SECOND),

 IF(n=10,'EN_CURSO',IF(n IN(3,7),'CANCELADO','FINALIZADO')),SHA2(UUID(),256)

FROM (SELECT 1 n UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4 UNION ALL SELECT 5 UNION ALL SELECT 6 UNION ALL SELECT 7 UNION ALL SELECT 8 UNION ALL SELECT 9 UNION ALL SELECT 10) s;


INSERT INTO objetos(id_intento,id_tipo_objeto,codigo)

SELECT i.id_intento,t.id_tipo_objeto,CONCAT(ELT(t.id_tipo_objeto,'ESF','CUB','PIR','HEX'),'-0',n.n) FROM intentos i CROSS JOIN tipos_objetos t CROSS JOIN (SELECT 1 n UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4 UNION ALL SELECT 5) n;


INSERT INTO resultados_contenedor(id_intento,id_contenedor,total_esperado) SELECT i.id_intento,c.id_contenedor,5 FROM intentos i CROSS JOIN contenedores c;


INSERT INTO eventos_clasificacion(id_intento,id_objeto,id_contenedor,es_correcto,fecha_hora,tiempo_transcurrido_ms,clave_evento)

SELECT i.id_intento,o.id_objeto,MOD(o.id_tipo_objeto,4)+1,0,i.fecha_hora_inicio+INTERVAL (o.id_tipo_objeto*2) SECOND,o.id_tipo_objeto*2000,UUID()

FROM objetos o JOIN intentos i USING(id_intento) WHERE RIGHT(o.codigo,1)='1' AND o.id_tipo_objeto<=MOD(i.id_intento,5);


INSERT INTO eventos_clasificacion(id_intento,id_objeto,id_contenedor,es_correcto,fecha_hora,tiempo_transcurrido_ms,clave_evento)

SELECT i.id_intento,o.id_objeto,o.id_tipo_objeto,1,i.fecha_hora_inicio+INTERVAL ((o.id_tipo_objeto-1)*35+CAST(RIGHT(o.codigo,1) AS UNSIGNED)*6+10) SECOND,((o.id_tipo_objeto-1)*35+CAST(RIGHT(o.codigo,1) AS UNSIGNED)*6+10)*1000,UUID()

FROM objetos o JOIN intentos i USING(id_intento) WHERE (o.id_tipo_objeto-1)*5+CAST(RIGHT(o.codigo,1) AS UNSIGNED)<=CASE i.id_intento WHEN 3 THEN 12 WHEN 7 THEN 8 WHEN 10 THEN 15 ELSE 20 END;


UPDATE resultados_contenedor r JOIN (SELECT id_intento,id_contenedor,MIN(fecha_hora) primero,MAX(fecha_hora) ultimo,COUNT(*) cantidad FROM eventos_clasificacion WHERE es_correcto=1 GROUP BY id_intento,id_contenedor) e USING(id_intento,id_contenedor) SET r.fecha_primer_acierto=e.primero,r.fecha_finalizacion=IF(e.cantidad=r.total_esperado,e.ultimo,NULL);

COMMIT;


CALL sp_obtener_ultimos_intentos();

CALL sp_obtener_dashboard(10);

CALL sp_obtener_historico_eventos(10);


-- Prueba de escritura: generar token aleatorio seguro en el backend; ejemplo local solamente.

-- SET @token=HEX(RANDOM_BYTES(32));

-- CALL sp_iniciar_intento(SHA2(@token,256),@id);

-- CALL sp_registrar_clasificacion(@id,@token,'ESF-01',1,UUID());

-- CALL sp_cancelar_intento(@id,@token);
