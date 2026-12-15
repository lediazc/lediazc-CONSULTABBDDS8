-- ****************************************************************************
-- ****************************************************************************
-- Caso 1 -------------
-- ****************************************************************************
-- ****************************************************************************


--===============================================
-- USUARIO: SYSTEM
--===============================================

-- CREACIÓN DE USUARIOS --------------------------
-- Se crea Usuario "PRY2205_USER1"(Propietario)
CREATE USER PRY2205_USER1 IDENTIFIED BY "DBMS!owner"
DEFAULT TABLESPACE USERS
TEMPORARY TABLESPACE TEMP
QUOTA UNLIMITED ON USERS;

GRANT CREATE SESSION TO PRY2205_USER1;

-- Se crea Usuario "PRY2205_USER2"(desarrollador)
CREATE USER PRY2205_USER2 IDENTIFIED BY "DBMS!dev"
DEFAULT TABLESPACE USERS
TEMPORARY TABLESPACE TEMP
QUOTA 0 ON USERS;

GRANT CREATE SESSION TO PRY2205_USER2;

-- CREACIÓN DE ROLES --------------------------
CREATE ROLE PRY2205_ROL_D;
CREATE ROLE PRY2205_ROL_P;

-- ASIGNACIÓN DE ROLES --------------------------
GRANT PRY2205_ROL_D TO PRY2205_USER1;
GRANT PRY2205_ROL_P TO PRY2205_USER2;

--PRIVILEGIOS
-- Rol owner ----
GRANT 
    CREATE TABLE,
    CREATE VIEW,
    CREATE SYNONYM,
    CREATE PUBLIC SYNONYM
TO PRY2205_ROL_D;


-- Rol dev ----
GRANT 
    CREATE SEQUENCE,
    CREATE PROCEDURE,
    CREATE ROLE
TO PRY2205_ROL_P;


--===============================================
-- USUARIO: OWNER/PRY2205_USER1
--===============================================
-- Primero ejecutar este script para formatear la fecha
ALTER SESSION SET NLS_DATE_FORMAT = 'DD-MM-YYYY';

-- EJECUCIÓN DEL SCRIPT DE CREACION Y POBLAMIENTO DEL MODELO DE DATOS PROPORCIONADOS.

-- PRIVILEGIOS ROL dev -----
-- lectura -----------------
GRANT SELECT ON PRESTAMO TO PRY2205_ROL_P;
GRANT SELECT ON ALUMNO TO PRY2205_ROL_P;
GRANT SELECT ON LIBRO TO PRY2205_ROL_P;
GRANT SELECT ON CARRERA TO PRY2205_ROL_P;
GRANT SELECT ON VALOR_MULTA_PRESTAMO TO PRY2205_ROL_P;
GRANT SELECT ON REBAJA_MULTA TO PRY2205_ROL_P;


-- almacenar -----------------
GRANT INSERT ON DETALLE_PRESTAMO_MENSUAL TO PRY2205_ROL_P;

-- CREACIÓN DE SINÓNIMOS
-- públicos
CREATE PUBLIC SYNONYM SYN_PRESTAMO
FOR PRY2205_USER1.PRESTAMO;

CREATE PUBLIC SYNONYM SYN_ALUMNO
FOR PRY2205_USER1.ALUMNO;

CREATE PUBLIC SYNONYM SYN_LIBRO
FOR PRY2205_USER1.LIBRO;

CREATE PUBLIC SYNONYM SYN_CARRERA
FOR PRY2205_USER1.CARRERA;

CREATE PUBLIC SYNONYM SYN_VALOR_MULTA
FOR PRY2205_USER1.VALOR_MULTA_PRESTAMO;

CREATE PUBLIC SYNONYM SYN_REBAJA_MULTA
FOR PRY2205_USER1.REBAJA_MULTA;

CREATE PUBLIC SYNONYM SYN_DETALLE_PRESTAMO
FOR PRY2205_USER1.DETALLE_PRESTAMO_MENSUAL;

-- privados
CREATE SYNONYM PRIV_ALUMNO
FOR PRY2205_USER1.ALUMNO;

CREATE SYNONYM PRIV_CARRERA
FOR PRY2205_USER1.CARRERA;

CREATE SYNONYM PRIV_DETALLE_PRESTAMO
FOR PRY2205_USER1.DETALLE_PRESTAMO_MENSUAL;

--===============================================
-- USUARIO: DEV/PRY2205_USER2
--===============================================

-- No se usa en el caso 1

-- ****************************************************************************
-- ****************************************************************************
-- Caso 2 -------------
-- ****************************************************************************
-- ****************************************************************************


--===============================================
-- USUARIO: SYSTEM
--===============================================

-- No se usa en el caso 2

--===============================================
-- USUARIO: OWNER/PRY2205_USER1
--===============================================

-- No se usa en el caso 2

--===============================================
-- USUARIO: DEV/PRY2205_USER2
--===============================================

-- Creación de secuencia
CREATE SEQUENCE SEQ_DET_PRESTAMO_MENSUAL
START WITH 1
INCREMENT BY 1
NOCACHE
NOCYCLE;

-- GENERACION Y ALMACENAMIENTO DEL INFORME MENSUAL
-- Se insertan los registros obtenidos de la consulta
INSERT INTO SYN_DETALLE_PRESTAMO(
    correlativo,
    fecha_proceso,
    prestamoid,
    libro,
    ejemplarid,
    alumno,
    carrera,
    dias_atraso_devolucion,
    valor_multa
)

-- Consultabase del informe 
SELECT
    SEQ_DET_PRESTAMO_MENSUAL.NEXTVAL AS "CORRELATIVO",
    TO_CHAR(SYSDATE, 'MM/YYYY') AS "FECHA_PROCESO",
    p.prestamoid AS "PRESTAMOID",
    l.nombre_libro AS "LIBRO",
    p.ejemplarid AS "EJEMPLARID",
    INITCAP(a.nombre || ' ' || a.apaterno || ' ' || a.amaterno) AS "ALUMNO",
    c.descripcion AS "CARRERA",
    
    CASE
        WHEN TRUNC(p.fecha_entrega) < TRUNC(p.fecha_termino)
        THEN 0
        ELSE TRUNC(p.fecha_entrega) - TRUNC(p.fecha_termino)
    END AS "DIAS_ATRASO_DEVOLUCION",
    
    ROUND(    
        NVL((
            SELECT MAX(m.valor_multa)
            FROM SYN_VALOR_MULTA m
            WHERE (
                CASE
                    WHEN TRUNC(p.fecha_entrega) < TRUNC(p.fecha_termino)
                    THEN 0
                    ELSE TRUNC(p.fecha_entrega) - TRUNC(p.fecha_termino)
                END
            ) BETWEEN m.cant_dias_ini AND m.cant_dias_ter),0) * (1- NVL(r.porc_rebaja_multa, 0)/100)
    ) AS "VALOR_MULTA"
    
FROM SYN_PRESTAMO p
JOIN SYN_LIBRO l ON p.libroid = l.libroid
JOIN SYN_ALUMNO a ON p.alumnoid = a.alumnoid
JOIN SYN_CARRERA c ON a.carreraid = c.carreraid
LEFT JOIN SYN_REBAJA_MULTA r ON a.carreraid = r.carreraid

WHERE p.fecha_inicio >= TRUNC(ADD_MONTHS(SYSDATE, -12), 'MM')
AND p.fecha_inicio < ADD_MONTHS(TRUNC(SYSDATE, 'MM'), -11);

-- CONFIRMACION DE REGISTROS INSERTADOS
COMMIT;


-- ****************************************************************************
-- ****************************************************************************
-- Caso 3 -------------
-- ****************************************************************************
-- ****************************************************************************


--===============================================
-- USUARIO: SYSTEM
--===============================================

-- No se usa en el caso 3

--===============================================
-- USUARIO: OWNER/PRY2205_USER1
--===============================================
-- 3.1-------------------------------------------
-- CREACION DE VISTA DE SOLO LECTURA DEL INFORME MENSUAL
CREATE OR REPLACE VIEW VW_RESUMEN_PRESTAMO_MENSUAL AS
SELECT
    ROW_NUMBER() OVER (ORDER BY d.carrera ASC, d.fecha_proceso) AS "CORRELATIVO",
    d.fecha_proceso AS "FECHA_PROCESO",
    d.carrera AS "CARRERA",
    (
        SELECT COUNT(*)
        FROM PRIV_ALUMNO a
        JOIN PRIV_CARRERA c ON a.carreraid = c.carreraid
        WHERE c.descripcion = d.carrera
    ) AS "TOTAL_ALUMNOS_CARRERA",
    COUNT(DISTINCT d.alumno) AS "TOTAL_ALUMNOS_SOLIC_LIBRO",
    SUM(
        CASE
            WHEN d.dias_atraso_devolucion = 0 THEN 1
            ELSE 0
        END    
    ) AS "TOTAL_DEVOL_EN_PLAZO",
    SUM(
        CASE
            WHEN d.dias_atraso_devolucion > 0 THEN 1
            ELSE 0
        END    
    ) AS "TOTAL_DEVOL_FUERA_PLAZO",
    
    SUM(d.valor_multa) AS "VALOR_TOTAL_MULTA"
    
FROM PRIV_DETALLE_PRESTAMO d
GROUP BY d.fecha_proceso, d.carrera
ORDER BY d.carrera ASC
WITH READ ONLY;

-- 3.2-------------------------------------------
-- PLAN DE EJECUCION ANTES DE CREAR LOS INDICES
EXPLAIN PLAN FOR
SELECT *
FROM VW_RESUMEN_PRESTAMO_MENSUAL
ORDER BY carrera ASC;


SELECT *
FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, NULL, 'ALL'));

-- CREACION DE INDICES

CREATE INDEX IDX_ALUMNO_CARRERAID ON ALUMNO(carreraid);
CREATE INDEX IDX_CARRERA_DESCRIPCION ON CARRERA(descripcion);

-- PLAN DE EJECUCION DESPUES DE CREAR LOS INDICES
EXPLAIN PLAN FOR
SELECT *
FROM VW_RESUMEN_PRESTAMO_MENSUAL
ORDER BY carrera ASC;

SELECT *
FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, NULL, 'ALL'));
--===============================================
-- USUARIO: DEV/PRY2205_USER2
--===============================================

-- No se usa en el caso 3
