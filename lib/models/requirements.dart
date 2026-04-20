class Requirements {
  final String resumen;
  final List<String> problemasIdentificados;
  final List<String> usuariosDelSistema;
  final List<RequisitoFuncional> requisitosFuncionales;
  final List<RequisitoNoFuncional> requisitosNoFuncionales;
  final List<HistoriaDeUsuario> historiasDeUsuario;
  final List<CasoDeUso> casosDeUso;
  final List<String> restricciones;
  final List<String> supuestos;
  final List<String> proximosPasos;
  final String mermaidFlow;

  Requirements({
    required this.resumen,
    required this.problemasIdentificados,
    required this.usuariosDelSistema,
    required this.requisitosFuncionales,
    required this.requisitosNoFuncionales,
    required this.historiasDeUsuario,
    required this.casosDeUso,
    required this.restricciones,
    required this.supuestos,
    required this.proximosPasos,
    this.mermaidFlow = '',
  });

  factory Requirements.fromJson(Map<String, dynamic> json) {
    return Requirements(
      resumen: json['resumen'] ?? '',
      problemasIdentificados:
          List<String>.from(json['problemas_identificados'] ?? []),
      usuariosDelSistema:
          List<String>.from(json['usuarios_del_sistema'] ?? []),
      requisitosFuncionales: (json['requisitos_funcionales'] as List? ?? [])
          .map((e) => RequisitoFuncional.fromJson(e))
          .toList(),
      requisitosNoFuncionales:
          (json['requisitos_no_funcionales'] as List? ?? [])
              .map((e) => RequisitoNoFuncional.fromJson(e))
              .toList(),
      historiasDeUsuario: (json['historias_de_usuario'] as List? ?? [])
          .map((e) => HistoriaDeUsuario.fromJson(e))
          .toList(),
      casosDeUso: (json['casos_de_uso'] as List? ?? [])
          .map((e) => CasoDeUso.fromJson(e))
          .toList(),
      restricciones: List<String>.from(json['restricciones'] ?? []),
      supuestos: List<String>.from(json['supuestos'] ?? []),
      proximosPasos: List<String>.from(json['proximos_pasos'] ?? []),
      mermaidFlow: json['mermaid_flow'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'resumen': resumen,
      'problemas_identificados': problemasIdentificados,
      'usuarios_del_sistema': usuariosDelSistema,
      'requisitos_funcionales':
          requisitosFuncionales.map((e) => e.toJson()).toList(),
      'requisitos_no_funcionales':
          requisitosNoFuncionales.map((e) => e.toJson()).toList(),
      'historias_de_usuario':
          historiasDeUsuario.map((e) => e.toJson()).toList(),
      'casos_de_uso': casosDeUso.map((e) => e.toJson()).toList(),
      'restricciones': restricciones,
      'supuestos': supuestos,
      'proximos_pasos': proximosPasos,
      'mermaid_flow': mermaidFlow,
    };
  }
}

class RequisitoFuncional {
  final String id;
  final String descripcion;
  final String prioridad;

  RequisitoFuncional({
    required this.id,
    required this.descripcion,
    required this.prioridad,
  });

  factory RequisitoFuncional.fromJson(Map<String, dynamic> json) {
    return RequisitoFuncional(
      id: json['id'] ?? '',
      descripcion: json['descripcion'] ?? '',
      prioridad: json['prioridad'] ?? 'Media',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'descripcion': descripcion,
        'prioridad': prioridad,
      };
}

class RequisitoNoFuncional {
  final String id;
  final String descripcion;
  final String prioridad;

  RequisitoNoFuncional({
    required this.id,
    required this.descripcion,
    required this.prioridad,
  });

  factory RequisitoNoFuncional.fromJson(Map<String, dynamic> json) {
    return RequisitoNoFuncional(
      id: json['id'] ?? '',
      descripcion: json['descripcion'] ?? '',
      prioridad: json['prioridad'] ?? 'Media',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'descripcion': descripcion,
        'prioridad': prioridad,
      };
}

class HistoriaDeUsuario {
  final String id;
  final String como;
  final String quiero;
  final String para;
  final List<String> criteriosAceptacion;

  HistoriaDeUsuario({
    required this.id,
    required this.como,
    required this.quiero,
    required this.para,
    required this.criteriosAceptacion,
  });

  factory HistoriaDeUsuario.fromJson(Map<String, dynamic> json) {
    return HistoriaDeUsuario(
      id: json['id'] ?? '',
      como: json['como'] ?? '',
      quiero: json['quiero'] ?? '',
      para: json['para'] ?? '',
      criteriosAceptacion:
          List<String>.from(json['criterios_aceptacion'] ?? []),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'como': como,
        'quiero': quiero,
        'para': para,
        'criterios_aceptacion': criteriosAceptacion,
      };
}

class CasoDeUso {
  final String id;
  final String nombre;
  final String actor;
  final List<String> flujoPrincipal;
  final List<String> flujoAlternativo;

  CasoDeUso({
    required this.id,
    required this.nombre,
    required this.actor,
    required this.flujoPrincipal,
    required this.flujoAlternativo,
  });

  factory CasoDeUso.fromJson(Map<String, dynamic> json) {
    return CasoDeUso(
      id: json['id'] ?? '',
      nombre: json['nombre'] ?? '',
      actor: json['actor'] ?? '',
      flujoPrincipal: List<String>.from(json['flujo_principal'] ?? []),
      flujoAlternativo: List<String>.from(json['flujo_alternativo'] ?? []),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'nombre': nombre,
        'actor': actor,
        'flujo_principal': flujoPrincipal,
        'flujo_alternativo': flujoAlternativo,
      };
}
