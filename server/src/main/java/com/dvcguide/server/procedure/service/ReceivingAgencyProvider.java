package com.dvcguide.server.procedure.service;

import com.dvcguide.server.procedure.dto.ProcedureDetail;
import java.util.List;
import java.util.Set;

/** Provider boundary. Results must already refer to persisted procedure/agency links. */
public interface ReceivingAgencyProvider {
    String name();
    List<ProcedureDetail.Agency> find(int procedureId, Set<Integer> localityIds);
}
