package com.kcdformes.architecture;

import com.tngtech.archunit.core.importer.ImportOption;
import com.tngtech.archunit.junit.AnalyzeClasses;
import com.tngtech.archunit.junit.ArchTest;
import com.tngtech.archunit.lang.ArchRule;

import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.classes;
import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.noClasses;

/** Frontières de l'architecture hexagonale (AGENTS.md, principe 2) : une violation fait échouer la CI. */
@AnalyzeClasses(packages = "com.kcdformes", importOptions = ImportOption.DoNotIncludeTests.class)
class HexagonalArchitectureTest {

    @ArchTest
    static final ArchRule le_domaine_ne_depend_que_du_jdk = classes()
            .that().resideInAPackage("..domain..")
            .should().onlyDependOnClassesThat().resideInAnyPackage("com.kcdformes.domain..", "java..");

    @ArchTest
    static final ArchRule l_application_ignore_l_infrastructure = noClasses()
            .that().resideInAPackage("..application..")
            .should().dependOnClassesThat().resideInAPackage("com.kcdformes.infrastructure..");

    @ArchTest
    static final ArchRule l_application_ignore_les_technologies = noClasses()
            .that().resideInAPackage("..application..")
            .should().dependOnClassesThat().resideInAnyPackage(
                    "jakarta.persistence..", "org.hibernate..", "org.springframework.data..",
                    "org.springframework.web..", "org.springframework.http..", "org.springframework.messaging..");

    @ArchTest
    static final ArchRule le_web_et_le_websocket_n_accedent_pas_a_la_persistance = noClasses()
            .that().resideInAnyPackage("..infrastructure.web..", "..infrastructure.ws..")
            .should().dependOnClassesThat().resideInAPackage("..infrastructure.persistence..");
}
